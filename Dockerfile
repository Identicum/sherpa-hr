FROM ghcr.io/identicum/python-flask:latest

COPY requirements.txt requirements.txt
RUN pip install -r requirements.txt

COPY ./app/ /app

RUN apk add --no-cache postgresql-client
COPY ./db/ /db/
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENV INITIALIZE_DATABASE=false

ENTRYPOINT ["/entrypoint.sh"]
