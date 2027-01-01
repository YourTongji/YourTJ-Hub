package forum

import (
	"errors"
	"net/http"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/academyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
)

func academyFailure(err error) component.Response {
	switch {
	case errors.Is(err, academy.ErrChanged):
		return component.BuildResponse(http.StatusConflict, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	case errors.Is(err, academyservice.ErrInvalid), errors.Is(err, courseservice.ErrReviewInvalidCursor):
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	return component.BuildResponse(http.StatusServiceUnavailable, component.FailDataCode(component.MessageOperationFailed, nil))
}

func academyEnabled() bool { return preferences.GetBool("academy.enabled", true) }

func allowScopedReview() bool {
	return academyEnabled() && preferences.GetBool("academy.scopedWrites", true)
}

func AcademyCourses(req component.BetterRequest[academyservice.Query]) component.Response {
	if !academyEnabled() {
		return component.BuildResponse(http.StatusServiceUnavailable, component.FailDataCode(component.MessageOperationFailed, nil))
	}
	result, err := academyservice.Default.Search(req.GinContext.Request.Context(), dbconnect.Connect(), req.Params)
	if err != nil {
		return academyFailure(err)
	}
	req.GinContext.Header("Cache-Control", "no-store")
	if !preferences.GetBool("academy.related", true) {
		for i := range result.Items {
			result.Items[i].Related = []academyservice.Identity{}
		}
	}
	return component.SuccessResponse(result)
}

func AcademyReviews(req component.BetterRequest[courseservice.AcademyReviewQuery]) component.Response {
	if !academyEnabled() {
		return component.BuildResponse(http.StatusServiceUnavailable, component.FailDataCode(component.MessageOperationFailed, nil))
	}
	req.GinContext.Header("Cache-Control", "private, no-store")
	result, err := courseservice.ListAcademicReviews(req.GinContext.Request.Context(), req.UserId, req.Params)
	if err != nil {
		return academyFailure(err)
	}
	return component.SuccessResponse(result)
}
