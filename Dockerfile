FROM python:3.11-slim AS builder

WORKDIR /build

ARG VERSION=0.0.0
ENV SETUPTOOLS_SCM_PRETEND_VERSION=${VERSION}

COPY pyproject.toml README.md LICENSE ./
COPY mcp_generator/ ./mcp_generator/

RUN pip wheel --no-cache-dir --wheel-dir /wheels .

FROM python:3.11-slim

# OpenAPI Generator needs Node.js for its CLI and Java for the generator itself
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl default-jre-headless \
    && curl -fsSL https://deb.nodesource.com/setup_26.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && npm install -g @openapitools/openapi-generator-cli \
    && npm cache clean --force

COPY --from=builder /wheels /wheels
RUN pip install --no-cache-dir --no-index --find-links /wheels mcp-generator \
    && rm -rf /wheels

ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1

# The CLI downloads its JAR on first use, which the non-root user may not do
RUN openapi-generator-cli version

RUN useradd -m -u 1000 mcpgen \
    && mkdir -p /app/specs /app/output \
    && chown -R mcpgen:mcpgen /app
USER mcpgen

VOLUME ["/app/specs", "/app/output"]
WORKDIR /app/output

ENTRYPOINT ["generate-mcp"]
CMD ["--help"]

# Build: docker build -t mcp-generator .
# Run: docker run -v $(pwd)/specs:/app/specs -v $(pwd)/output:/app/output mcp-generator --file /app/specs/openapi.yaml
# Shell: docker run -it --rm --entrypoint sh mcp-generator
