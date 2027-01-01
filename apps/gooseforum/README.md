<div align="center">
  <img src="resource/static/pic/icon_300.webp" width="140"/>
  <h1>GooseForum</h1>
  <p>🚀 Modern Go + Vue 3 Forum System</p>

  <p>
    <a href="https://github.com/YourTongji/YourTJ-Hub/releases"><img src="https://img.shields.io/github/release/YourTongji/YourTJ-Hub.svg" alt="GitHub release"></a>
    <a href="https://github.com/avelino/awesome-go"><img src="https://awesome.re/mentioned-badge-flat.svg" alt="Mentioned in Awesome Go"></a>
    <a href="https://golang.org"><img src="https://img.shields.io/badge/Go-1.26+-blue.svg" alt="Go version"></a>
    <a href="https://tailwindcss.com"><img src="https://img.shields.io/badge/TailwindCSS-4-blue.svg" alt="TailwindCSS"></a>
    <a href="https://github.com/YourTongji/YourTJ-Hub/stargazers"><img src="https://img.shields.io/github/stars/YourTongji/YourTJ-Hub.svg?style=social" alt="GitHub stars"></a>
  </p>

  <p><a href="README_ZH.md">中文</a> | <a href="README.md">English</a></p>
</div>

> **Note**: this directory hosts the GooseForum fork inside the [YourTJ Hub](https://github.com/YourTongji/YourTJ-Hub) monorepo. It keeps the "Go + Vue in one binary" deployment shape while product, auth, search, data, mobile, and operations capabilities continuously evolve beyond upstream.

![GooseForum interface preview](../../screenshots/web/home.png)

## Quick Start

### Download and Run

Download the latest prebuilt binary from [GitHub Releases](https://github.com/YourTongji/YourTJ-Hub/releases), then start it:

```bash
tar -zxvf yourtj-hub_*.tar.gz
chmod +x ./yourtj-hub
./yourtj-hub serve
```

Open `http://localhost:5234`. The first registered user automatically becomes the administrator.

### Build from Source

Requirements:

Use the versions in the [local development guide](../../docs/development/local-development.md#dependencies)
for Go, Node.js and pnpm.

```bash
git clone --branch dev https://github.com/YourTongji/YourTJ-Hub.git
cd YourTJ-Hub/apps/gooseforum

cd resource && pnpm install --frozen-lockfile && pnpm build && cd ..
go build -o yourtj-hub -ldflags="-w -s" .

./yourtj-hub serve
```

Or from the monorepo root: `make build` produces the single binary at `bin/yourtj-hub`.

### Configuration

GooseForum creates `config.toml` on first startup. Configure a PostgreSQL 16+ database before starting the server.

```toml
[app]
env = "production"

[server]
port = 5234
url = "http://localhost"

[db.default]
connection = "postgres"
url = "host=127.0.0.1 user=postgres dbname=yourtj_dev sslmode=disable"
```

See [configuration documentation](docs/user/configuration.md) for PostgreSQL, mail, backup, security, and site settings.

### Admin Commands

```bash
./yourtj-hub migrate
./yourtj-hub set-user-admin <userId>
./yourtj-hub set-user-email <userId> <email>
./yourtj-hub set-user-password <userId> <password>
```

## What Is GooseForum?

GooseForum is a technical community platform built with Go, Gin, GORM, Vue 3, TypeScript, Vite, and TailwindCSS. It ships as a single executable, uses PostgreSQL, and provides a payload-driven SPA experience with server-rendered fallback pages for SEO and no-js access.

## Features

- Markdown topics, replies, categories, notifications, chat, drafts, and user profiles.
- Role and permission management with a full admin console.
- Responsive public UI for desktop and mobile.
- Theme workbench for light/dark theme preview and publishing.
- PostgreSQL for development, testing, deployments and attachment metadata.
- Payload-driven navigation with no-js GoHTML templates.
- Brand customization for logo, text, footer, and site assets.

## Development

In `apps/gooseforum`, run `go run . --help` to create `config.toml` if it is missing (an existing
file is preserved). Set `env = "local"` in its `[app]` section before starting the backend; the
generated default is `"production"`. See the [local setup guide](../../docs/development/local-development.md#startup).

```bash
# Backend with hot reload
air

# Public site and admin console
cd resource && pnpm dev
```

The admin console is served by the same Vue app under `/admin`; it does not require a separate frontend service.

For frontend dependency maintenance, run `pnpm audit --registry=https://registry.npmjs.org`
inside `resource`. Audit findings describe affected dependencies; assess the actual call path
separately. `resource/test/login-encryption.test.ts` verifies password-login interoperability
with RSA-OAEP/SHA-256 through WebCrypto and the dynamically loaded forge fallback.

Open `http://localhost:5234`; the backend proxies `/assets` to the Vite resource server on port 3010.

## Project Structure

```text
GooseForum/
├── app/                    # Backend code
│   ├── console/            # CLI commands
│   ├── http/               # Controllers, middleware, routes
│   ├── models/             # GORM models
│   └── service/            # Business services
├── resource/               # Vue 3 frontend, templates, static assets
│   ├── src/site/           # Public site
│   ├── src/admin/          # Admin console
│   ├── src/runtime/        # Payload runtime and shared browser helpers
│   └── templates/          # GoHTML fallback templates
├── docs/                   # Documentation
├── main.go
└── config.toml
```

## Deployment Notes

For production, place GooseForum behind a reverse proxy such as Nginx or Caddy, enable HTTPS, and configure database backups.

Minimal container image:

```dockerfile
FROM alpine:latest
RUN apk --no-cache add ca-certificates
WORKDIR /root/
COPY yourtj-hub .
CMD ["./yourtj-hub", "serve"]
```

## Documentation

- [Monorepo docs center](../../docs/README.md)
- [Configuration](docs/user/configuration.md)
- [Frontend Architecture](docs/architecture/resource-frontend.md)
- [UI Specification](docs/frontend/ui-spec.md)
- [中文 README](README_ZH.md)

## License

GooseForum upstream material retains the MIT License in [LICENSE](LICENSE). YourTJ-authored changes
and modules are licensed under [GPL-3.0-only](LICENSES.md). The original MIT
grant remains available for the upstream material.
