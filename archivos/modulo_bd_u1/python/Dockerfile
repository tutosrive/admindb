FROM python:3.12-slim
COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt
ENV PYTHONUNBUFFERED=1
WORKDIR /scripts
RUN pip install --no-cache-dir jupyterlab pandas matplotlib streamlit scikit-learn duckdb