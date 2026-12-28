FROM eclipse-temurin:21-jdk AS build
WORKDIR /src
COPY .mvn .mvn
COPY mvnw pom.xml ./
COPY src src
# Tests run in CI before the image is built.
RUN --mount=type=cache,target=/root/.m2 sh ./mvnw -q -B package -DskipTests \
 && java -Djarmode=tools -jar target/*.jar extract --destination /out \
 && mv /out/*.jar /out/app.jar

FROM eclipse-temurin:21-jre-alpine AS runtime
# Security fixes that came out after the base image was built. CI never caches this stage, so
# every release gets the latest ones.
RUN apk upgrade --no-cache
WORKDIR /app
COPY --from=build /out/lib lib
COPY --from=build /out/app.jar app.jar
# Start once and save the loaded classes, so every new pod starts faster.
RUN java -XX:ArchiveClassesAtExit=app.jsa -Dspring.context.exit=onRefresh -jar app.jar >/dev/null
# A numeric user lets Kubernetes check that the container is not running as root.
USER 10001:10001
EXPOSE 8080 8081
# Last, because it changes on every build and would invalidate the layers above.
ARG APP_VERSION=local
ENV APP_VERSION=$APP_VERSION
ARG GIT_COMMIT=unknown
# Links the published image to its code on GitHub, down to the exact commit.
LABEL org.opencontainers.image.source=https://github.com/sulaimaangit/gitops-kubernetes \
      org.opencontainers.image.version=$APP_VERSION \
      org.opencontainers.image.revision=$GIT_COMMIT
ENTRYPOINT ["java", "-XX:SharedArchiveFile=app.jsa", "-XX:MaxRAMPercentage=70", "-jar", "app.jar"]
