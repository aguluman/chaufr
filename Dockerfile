FROM ocaml/opam:debian-11-ocaml-5.3 AS builder

WORKDIR /app
COPY . /app

RUN sudo apt-get update && sudo apt-get install -y libpq-dev pkg-config
RUN opam install dune caqti caqti-driver-postgresql dream --yes
RUN dune build ./bin/main.exe


FROM debian:bullseye-slim

RUN apt-get update && apt-get install -y libpq5 ca-certificates

COPY --from=builder /app/_build/default/bin/main.exe /chaufr
EXPOSE 8080

CMD ["/chaufr"]