ARG RUBY_VERSION=3.4.8
FROM ruby:${RUBY_VERSION}-slim-bookworm AS base

WORKDIR /rails
ENV RAILS_ENV=production \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_WITHOUT=development:test \
    RAILS_LOG_TO_STDOUT=1

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y libpq5 libyaml-0-2 tzdata && \
    rm -rf /var/lib/apt/lists/*

FROM base AS build
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential libpq-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists/*

COPY Gemfile Gemfile.lock ./
RUN gem install bundler -v 4.0.21 --no-document && bundle install

FROM base
RUN gem install bundler -v 4.0.21 --no-document && \
    groupadd --gid 1000 rails && \
    useradd --uid 1000 --gid 1000 --create-home rails

COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --chown=rails:rails . .
RUN chmod +x bin/rails bin/rake && \
    mkdir -p storage tmp/pids tmp/cache log && \
    chown -R rails:rails storage tmp log

USER rails
EXPOSE 3000
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
