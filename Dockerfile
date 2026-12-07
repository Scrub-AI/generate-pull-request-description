FROM python:3.10.7-slim

# GitHub builds this image on every run of the action, so keep the build quick and free of apt-get: Debian bullseye,
# which this image is based on, is past its end of life and may leave the mirrors. Installing from a source archive
# rather than `git+https` means git isn't needed.
RUN pip3 install --no-cache-dir --disable-pip-version-check https://github.com/octue/generate-pull-request-description/archive/refs/tags/1.0.0.beta-2.tar.gz

COPY generate_pull_request_description/entrypoint.sh /entrypoint.sh

RUN chmod +x entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
