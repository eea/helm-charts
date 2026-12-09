# Scrubber app image: gem-baked Ruby proxy in front of Elasticsearch.
# The app source lives in files/scrubber/ (the release is the source of
# truth); this Dockerfile only bakes it into a runtime image so pods need
# no internet at boot.
#
# Build (from sources/nlp-service/):
#   docker build -f scrubber/Dockerfile -t eeacms/nlp-service:scrubber-vX.Y.Z .
FROM ruby:3.4.13-alpine AS build
RUN apk add --no-cache build-base zlib-dev
WORKDIR /app
COPY files/scrubber/Gemfile files/scrubber/Gemfile.lock ./
RUN bundle install

FROM ruby:3.4.13-alpine
WORKDIR /app
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY files/scrubber/ ./

EXPOSE 9292

CMD ["bundle", "exec", "puma", "-p", "9292", "-e", "production", "config.ru"]
