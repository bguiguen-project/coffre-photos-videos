# coffre-photos-videos

<!-- One sentence: what the project does, and for whom. -->

## Requirements

- Git
- Docker with Docker Compose 2.20 or later, for the documentation and the services
<!-- The tools of the language, with their version. -->

## Getting started

<!-- The shortest way to see the project run. A desktop application or a command starts from app/,
without .env nor Docker: replace the lines below. -->

```bash
git clone https://github.com/bguiguen-project/coffre-photos-videos.git
cd coffre-photos-videos
cp .env.example .env
```

Fill in the empty values in `.env`, then start the services:

```bash
docker compose up -d --build
```

## Where things are

| Place | Content |
|---|---|
| `app/` | The application: code, tests, Docker image |
| `docs/` | The documentation |
| The root | Only what concerns the whole repository: Git, CI, variables |

Where to put a new file:
[Project structure](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/project-structure.md).

## Contributing

1. Create a branch from `develop`: `feature/`, `fix/`, `refactor/` or `doc/`.
2. Bump `VERSION` in `.env.example` in the first commit.
3. Open a Pull Request to `develop`.

The complete rules are in the
[Git conventions](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/git-conventions.md).

## Bricks

This project is assembled from reusable bricks. The `.bricks` file lists them with
their version. To update one, see
[Starting a project](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/starting-a-project.md#update-a-brick).
