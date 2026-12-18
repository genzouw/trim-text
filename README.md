# trim-text

[![Docker Build](https://img.shields.io/github/actions/workflow/status/genzouw/trim-text/docker-build.yml?branch=main&event=push&label=docker%20build&style=for-the-badge)](https://github.com/genzouw/trim-text/actions/workflows/docker-build.yml)
[![OpenSSF Best Practices](https://img.shields.io/badge/OpenSSF_Best_Practices-in_progress-yellow?style=for-the-badge)](https://www.bestpractices.dev/)
[![OpenSSF Scorecard](https://api.securityscorecards.dev/projects/github.com/genzouw/trim-text/badge)](https://scorecard.dev/viewer/?uri=github.com/genzouw/trim-text)

## Description

This Docker image is intended to provide a UI that integrates command line text cut operations.

The image is published to the GitHub Container Registry as `ghcr.io/genzouw/trim-text`. On every push to `main`, the Docker Build workflow publishes the image that passed its scans and tests. Each image is tagged `sha-<first 7 characters of the commit>`, and the image built from the latest commit on `main` is also tagged `latest`.

The Docker Hub image `genzouw/trim-text` has not been updated since February 2020. It is based on an Alpine Linux release that is no longer supported, runs as root, and does not validate option values. Use `ghcr.io/genzouw/trim-text` instead.

## Demo

```bash
# Create sample file.
$ cat >sample.txt <<EOF
1****
*2***
**3**
***4*
****5
EOF

# Remove one line from top and bottom, and one character from left and right of each line
$ cat sample.txt | docker run -i ghcr.io/genzouw/trim-text -t1 -b1 -l1 -r1
2**
*3*
**4

# Same as previous example
$ docker run -i ghcr.io/genzouw/trim-text -t1 -b1 -l1 -r1 < sample.txt
2**
*3*
**4
```

It is convenient to set the following aliases.

```bash
echo "alias tt='docker run -i ghcr.io/genzouw/trim-text'" >> ~/.bashrc

alias tt='docker run -i ghcr.io/genzouw/trim-text'
```

## Requirements

- [Docker](https://www.docker.com)

## Installation

No installation is required.

## Usage

You have the following options:

- `-t` : Number of lines to trim from **top**
- `-b` : Number of lines to trim from **bottom**
- `-l` : Number of characters to trim from **left** of each line
- `-r` : Number of characters to trim from **right** of each line

`-l` and `-r` count UTF-8 characters, not bytes, regardless of the locale.
A line with no more characters than the sum of `-l` and `-r` becomes an empty line.
Only LF separates lines, so the CR of a CRLF line ending counts as one character.

## CI/CD Policy (For Contributors and AI Agents)

This repository's CI/CD uses **only services that are free for public OSS repositories**. Some workflows require paid or metered LLM API keys to be configured as GitHub Secrets. Examples include `GEMINI_API_KEY`, `OPENAI_API_KEY`, and `ANTHROPIC_API_KEY`. Such workflows are **not accepted**, and PRs adding them will be closed.

This section is for AI coding agents and contributors planning to add a CI service. Examples of such agents include Jules, Codex, Copilot Agent, and Claude Code. Please read [`AGENTS.md`](AGENTS.md) and [`docs/AI_AUTOMATION.md`](docs/AI_AUTOMATION.md#cicd-で利用するサービスのポリシー) first.

## License

This software is released under the MIT License, see LICENSE.

## Author Information

[genzouw](https://genzouw.com)

- Twitter : @genzouw ( <https://twitter.com/genzouw> )
- Facebook : genzouw ( <https://www.facebook.com/genzouw> )
- LinkedIn : genzouw ( <https://www.linkedin.com/in/genzouw/> )
- Gmail : <genzouw@gmail.com>
