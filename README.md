# trim-text

[![Docker Pulls](https://img.shields.io/docker/pulls/genzouw/trim-text.svg?style=for-the-badge)](https://hub.docker.com/r/genzouw/trim-text/)
[![Docker Cloud Automated build](https://img.shields.io/docker/cloud/automated/genzouw/trim-text.svg?style=for-the-badge)](https://hub.docker.com/r/genzouw/trim-text/)
[![OpenSSF Best Practices](https://img.shields.io/badge/OpenSSF_Best_Practices-in_progress-yellow?style=for-the-badge)](https://www.bestpractices.dev/)
[![OpenSSF Scorecard](https://api.securityscorecards.dev/projects/github.com/genzouw/trim-text/badge)](https://scorecard.dev/viewer/?uri=github.com/genzouw/trim-text)

## Description

This Docker image is intended to provide a UI that integrates command line text cut operations.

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

# Remove one line from top, bottom, left and right
$ cat sample.txt | docker run -i genzouw/trim-text -t1 -b1 -l1 -r1
2**
*3*
**4

# Same as previous example
$ docker run -i genzouw/trim-text -t1 -b1 -l1 -r1 < sample.txt
2**
*3*
**4
```

It is convenient to set the following aliases.

```bash
echo "alias tt='docker run -i genzouw/trim-text'" >> ~/.bashrc

alias tt='docker run -i genzouw/trim-text'
```

## Requirements

- [Docker](https://www.docker.com)

## Installation

No installation is required.

## Usage

You have the following options:

- `-t` : Number of characters to trim from **top**
- `-b` : Number of characters to trim from **bottom**
- `-l` : Number of characters to trim from **left**
- `-r` : Number of characters to trim from **right**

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
