FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app
COPY generate_logs.py /app/generate_logs.py
RUN useradd --system --uid 10001 --home-dir /nonexistent --shell /usr/sbin/nologin logger \
    && mkdir -p /var/log/demo \
    && chown -R logger:logger /app /var/log/demo
USER logger

CMD ["python", "/app/generate_logs.py"]
