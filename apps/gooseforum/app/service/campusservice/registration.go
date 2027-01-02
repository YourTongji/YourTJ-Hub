package campusservice

import (
	"context"
	"crypto/subtle"
	"log/slog"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
)

// Registration contains validated public fields. The HTTP boundary enforces the
// same username/password policy as password registration before hashing.
type Registration struct{ Username, PasswordHash string }

type pendingRegistration struct {
	Sealed, Redirect, Locale, CSRF string
	Expires                        time.Time
	Busy                           bool
}

type RegistrationStatus struct {
	CSRFToken string    `json:"csrfToken"`
	Email     string    `json:"email"`
	ExpiresAt time.Time `json:"expiresAt"`
}

func (s *Service) prepareRegistration(credentials Credentials, attempt *loginAttempt) (string, error) {
	sealed, err := s.config.seal(0, credentials)
	if err != nil {
		return "", err
	}
	if !attempt.Expires.After(time.Now()) {
		return "", ErrFlow
	}
	ticket := random()
	p := &pendingRegistration{Sealed: sealed, Redirect: attempt.Redirect, Locale: attempt.Locale, CSRF: random(), Expires: attempt.Expires}
	if err := flow(s, "registration", s.registrations, ticket, func(*pendingRegistration) (*pendingRegistration, error) { return p, nil }); err != nil {
		return "", err
	}
	return ticket, nil
}

// The cookie is HttpOnly. The independent CSRF value is readable only through a
// same-origin JSON request; a bearer token never substitutes for either proof.
func (s *Service) RegistrationStatus(ticket string) (RegistrationStatus, error) {
	var pending pendingRegistration
	if err := flow(s, "registration", s.registrations, ticket, func(p *pendingRegistration) (*pendingRegistration, error) {
		if p == nil || !p.Expires.After(time.Now()) {
			return nil, ErrFlow
		}
		pending = *p
		return p, nil
	}); err != nil {
		return RegistrationStatus{}, err
	}
	var credentials Credentials
	if err := s.config.open(0, pending.Sealed, &credentials); err != nil {
		return RegistrationStatus{}, err
	}
	return RegistrationStatus{CSRFToken: pending.CSRF, Email: credentials.StudentID + "@tongji.edu.cn", ExpiresAt: pending.Expires}, nil
}

func (s *Service) CompleteRegistration(ctx context.Context, ticket, csrf string, fields Registration, policy pageConfig.SecurityAndRegistration) (LoginResult, error) {
	var pending pendingRegistration
	if err := flow(s, "registration", s.registrations, ticket, func(p *pendingRegistration) (*pendingRegistration, error) {
		if p == nil || p.Busy || !p.Expires.After(time.Now()) || csrf == "" || subtle.ConstantTimeCompare([]byte(csrf), []byte(p.CSRF)) != 1 || fields.Username == "" || fields.PasswordHash == "" {
			return nil, ErrFlow
		}
		p.Busy = true
		pending = *p
		return p, nil
	}); err != nil {
		return LoginResult{}, err
	}
	success := false
	defer func() {
		if err := flow(s, "registration", s.registrations, ticket, func(p *pendingRegistration) (*pendingRegistration, error) {
			if success || p == nil {
				return nil, nil
			}
			p.Busy = false
			return p, nil
		}); err != nil {
			slog.Warn("campus registration cleanup failed")
		}
	}()
	result := LoginResult{Redirect: pending.Redirect}
	var credentials Credentials
	if err := s.config.open(0, pending.Sealed, &credentials); err != nil {
		return result, err
	}
	var err error
	result.User, result.Created, err = s.loginAccount(ctx, credentials, pending.Locale, policy, &fields)
	success = err == nil
	return result, err
}
