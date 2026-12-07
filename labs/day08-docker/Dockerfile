# ✅ Multi-stage, cache-friendly, small, non-root.

# ---- stage 1: build dependencies into a virtualenv (compilers etc. stay in this stage)
FROM python:3.12-slim AS builder
WORKDIR /build
RUN python -m venv /venv
ENV PATH=/venv/bin:$PATH
# Copy ONLY the dependency list first: this layer is cached until requirements.txt changes
COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# ---- stage 2: runtime image, with just the venv + code
FROM python:3.12-slim AS runtime
LABEL org.opencontainers.image.source="https://github.com/olg200492/devops-interview-prep"
ENV PATH=/venv/bin:$PATH \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
COPY --from=builder /venv /venv
WORKDIR /app
COPY --chown=app:app app/app.py .
# Numeric UID: lets Kubernetes verify runAsNonRoot (a user NAME like "app" cannot be verified)
USER 10001
EXPOSE 8000
HEALTHCHECK --interval=10s --timeout=2s --retries=3 \
  CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://localhost:8000/health').status==200 else 1)"
# ENTRYPOINT = the executable; CMD = default args (override with `docker run IMAGE --workers 4 ...`)
ENTRYPOINT ["gunicorn", "--bind", "0.0.0.0:8000"]
CMD ["--workers", "2", "app:app"]
