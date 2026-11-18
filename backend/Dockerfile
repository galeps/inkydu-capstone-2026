FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY main.py auth.py manage.py ./
RUN useradd --create-home appuser && mkdir /data && chown appuser:appuser /data && chmod 700 /data
ENV INKYDU_AUTH_DB=/data/auth.sqlite3
VOLUME ["/data"]
USER appuser
EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log"]
