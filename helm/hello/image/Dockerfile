# Stands in for an application image. Every build is a new image with a new
# creation time, which is what the newest-build strategy sorts by.
FROM busybox:1.36
ARG BUILD=0
RUN echo "$BUILD" > /build
CMD ["sh", "-c", "echo build $(cat /build); sleep infinity"]
