FROM rust:1.99.1-bookworm AS prism-build

WORKDIR /src
COPY --from=prism Cargo.toml Cargo.lock rust-toolchain.toml ./
COPY --from=prism src ./src
COPY --from=prism prism-core ./prism-core
RUN cargo build --locked --release

FROM node:24-bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    git curl ca-certificates gnupg ripgrep jq less unzip make build-essential poppler-utils procps tmux \
    php-cli composer chromium fonts-liberation \
    python3 python3-pip python3-venv \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN printf '%s\n' \
    'set -g default-terminal "screen-256color"' \
    'set -g focus-events on' \
    'set -as terminal-features ",*:256:RGB"' > /etc/tmux.conf

RUN curl -fsSL https://aka.ms/InstallAzureCLIDeb -o /tmp/install-azure-cli.sh \
    && bash /tmp/install-azure-cli.sh \
    && rm /tmp/install-azure-cli.sh \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://apt.releases.hashicorp.com/gpg -o /tmp/hashicorp.asc \
    && gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg /tmp/hashicorp.asc \
    && . /etc/os-release \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com ${VERSION_CODENAME} main" > /etc/apt/sources.list.d/hashicorp.list \
    && apt-get update && apt-get install -y --no-install-recommends terraform \
    && rm /tmp/hashicorp.asc \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update && apt-get install -y --no-install-recommends gh \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://packages.sury.org/php/apt.gpg -o /usr/share/keyrings/sury-php-archive-keyring.gpg \
    && . /etc/os-release \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/sury-php-archive-keyring.gpg] https://packages.sury.org/php/ ${VERSION_CODENAME} main" > /etc/apt/sources.list.d/sury-php.list \
    && apt-get update && apt-get install -y --no-install-recommends php8.4-cli php8.4-intl php8.4-mbstring \
    && update-alternatives --set php /usr/bin/php8.4 \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

ARG UID=1000
ARG GID=1000

RUN getent group ${GID} >/dev/null 2>&1 || groupadd -g ${GID} agent \
    && getent passwd ${UID} >/dev/null 2>&1 || useradd -u ${UID} -g ${GID} -m -s /bin/bash agent \
    && if [ ! -d /home/agent ]; then ln -s "$(getent passwd ${UID} | cut -d: -f6)" /home/agent; fi

USER ${UID}
ENV HOME=/home/agent
ENV LANG=C.UTF-8
ENV PATH=/home/agent/.cargo/bin:/home/agent/.local/bin:$PATH
ENV AGENT_BROWSER_EXECUTABLE_PATH=/usr/bin/chromium
WORKDIR /workspace

ARG RUST_VERSION=1.99.1
RUN curl -fsSL https://sh.rustup.rs -o /tmp/rustup-init.sh \
    && sh /tmp/rustup-init.sh -y --profile minimal --default-toolchain ${RUST_VERSION} --no-modify-path \
    && rm /tmp/rustup-init.sh

RUN npm config set prefix "${HOME}/.local" \
    && npm install -g typescript tsx agent-browser@0.39.0 agent-device@0.21.24 \
    && npm cache clean --force \
    && curl -LsSf https://astral.sh/uv/install.sh | sh \
    && uv tool install ruff@latest

ENV CLAUDE_CODE_TMUX_TRUECOLOR=1
RUN mkdir -p "${HOME}/.claude" \
    && curl -fsSL https://claude.ai/install.sh | bash

COPY --from=prism-build /src/target/release/prism /usr/local/bin/prism
COPY --from=prism --chown=${UID}:${GID} plugins/claude /opt/prism/plugins/claude
COPY --chown=${UID}:${GID} entrypoint.sh /usr/local/bin/claude-entrypoint
RUN chmod +x /usr/local/bin/claude-entrypoint

ENTRYPOINT ["claude-entrypoint"]
