FROM python:3.12-slim
COPY app/ /app/app
COPY requirments.txt .
WORKDIR /app
RUN ls -al
RUN pip install -r requirments.txt
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

