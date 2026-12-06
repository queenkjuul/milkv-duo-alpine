FROM alpine:latest

ENV DOCKER_BUILD=true

RUN mkdir /project
WORKDIR /project
COPY setup.sh /project/
RUN /project/setup.sh
WORKDIR /project