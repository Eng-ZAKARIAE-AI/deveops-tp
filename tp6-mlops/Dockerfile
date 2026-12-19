FROM python:3.11-slim
WORKDIR /app
COPY src/tp6_mlops/app.py .
RUN pip install flask
EXPOSE 5000
CMD ["python", "app.py"]