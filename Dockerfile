FROM python:3.12-alpine AS build
WORKDIR /src
COPY site site
COPY scripts/build-site.py scripts/build-site.py
COPY portable/build.py portable/build.py
COPY AppBundle/Info.plist AppBundle/Info.plist
RUN python scripts/build-site.py --github-repo oyatillonabijonov/tolk

FROM nginx:alpine
COPY --from=build /src/.build/site/ /usr/share/nginx/html/
EXPOSE 80
