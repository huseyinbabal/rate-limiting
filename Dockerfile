FROM openjdk:24-jdk-slim

WORKDIR /app

COPY target/rate-limiting-demo-1.0.0.jar app.jar

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]