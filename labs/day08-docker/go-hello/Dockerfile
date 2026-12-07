# Multi-stage taken to the extreme: compile in a 800 MB image, ship a static binary on "scratch".
FROM golang:1.23-alpine AS build
WORKDIR /src
COPY main.go .
RUN go mod init hello && CGO_ENABLED=0 go build -ldflags="-s -w" -o /hello

FROM scratch
COPY --from=build /hello /hello
USER 65534:65534
EXPOSE 8080
ENTRYPOINT ["/hello"]
