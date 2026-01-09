# ============================================
# Oracle APEX Production-Ready Server
# Parameterized Multi-Version Dockerfile
# ============================================
#
# Build arguments:
#   OL_VERSION          - Oracle Linux version (8, 9, 10)
#   JAVA_VERSION        - Java version (17, 21)
#   ORDS_DEPLOYMENT_MODE - ORDS mode (standalone, tomcat)
#   INSTALL_APEX        - Install APEX/ORDS (true, false)
#
# Usage:
#   ./build.sh build --ol-version 9 --db-version 23ai
#   or manually:
#   podman build --build-arg OL_VERSION=9 --build-arg JAVA_VERSION=17 ...
#

# Build arguments with defaults
ARG OL_VERSION=9
ARG JAVA_VERSION=17

# ============================================
# Stage 1: Build Stage
# ============================================
FROM oraclelinux:${OL_VERSION} AS baw-builder

# Re-declare ARGs after FROM
ARG OL_VERSION
ARG SRC_ORACLE_SQLCL
ARG SRC_ORACLE_SQLPLUS
ARG SRC_ORACLE_APEX
ARG SRC_ORACLE_ORDS
ARG INSTALL_APEX=true

# Install build dependencies
RUN dnf install -y \
    curl \
    unzip \
    ca-certificates \
    tar \
    gzip \
    file \
    && dnf clean all

# Set environment variables
ENV SRC_ORACLE_SQLCL=$SRC_ORACLE_SQLCL
ENV SRC_ORACLE_SQLPLUS=$SRC_ORACLE_SQLPLUS
ENV SRC_ORACLE_APEX=$SRC_ORACLE_APEX
ENV SRC_ORACLE_ORDS=$SRC_ORACLE_ORDS
ENV INSTALL_APEX=$INSTALL_APEX

RUN mkdir -p /usr/baw/app

WORKDIR /usr/baw/app

COPY ["LICENSE", "./"]

# Copy scripts to organized structure
COPY ./src/scripts/backbone/utils/*.sh /usr/baw/scripts/backbone/utils/
COPY ./src/scripts/cli/*.sh /usr/baw/scripts/cli/
COPY ./src/scripts/oracle/admin/*.sh /usr/baw/scripts/oracle/admin/
COPY ./src/scripts/oracle/mcp/*.sh /usr/baw/scripts/oracle/mcp/
COPY ./src/scripts/oracle/apex/*.sh /usr/baw/scripts/oracle/apex/
COPY ./src/scripts/backbone/build/*.sh /usr/baw/scripts/build/
COPY ./src/scripts/secrets/*.sh /usr/baw/scripts/secrets/
COPY ./src/scripts/secrets/providers/*.sh /usr/baw/scripts/secrets/providers/
COPY ./src/scripts/setup/*.sh /usr/baw/scripts/setup/
COPY ./src/scripts/install-with-secrets.sh /usr/baw/scripts/

# Set permissions for all scripts
RUN chmod +x /usr/baw/scripts/backbone/utils/*.sh && \
    chmod +x /usr/baw/scripts/cli/*.sh && \
    chmod +x /usr/baw/scripts/oracle/admin/*.sh && \
    chmod +x /usr/baw/scripts/oracle/mcp/*.sh && \
    chmod +x /usr/baw/scripts/oracle/apex/*.sh && \
    chmod +x /usr/baw/scripts/build/*.sh && \
    chmod +x /usr/baw/scripts/secrets/*.sh && \
    chmod +x /usr/baw/scripts/secrets/providers/*.sh && \
    chmod +x /usr/baw/scripts/setup/*.sh && \
    chmod +x /usr/baw/scripts/install-with-secrets.sh

WORKDIR /usr/baw/scripts
RUN mkdir -p /opt/oracle

# Install Oracle components (Instant Client + SQLcl)
ENV TERM=xterm
RUN /usr/baw/scripts/build/builder-startup.sh

# Download APEX and ORDS (conditional)
RUN if [ "$INSTALL_APEX" = "true" ]; then \
      /usr/baw/scripts/oracle/admin/download-apex-standalone.sh && \
      /usr/baw/scripts/oracle/admin/download-ords.sh; \
    else \
      echo "Skipping APEX/ORDS download (INSTALL_APEX=$INSTALL_APEX)"; \
    fi

# ============================================
# Stage 2: Runtime Stage
# ============================================
FROM oraclelinux:${OL_VERSION}

# Re-declare ARGs after FROM
ARG OL_VERSION
ARG JAVA_VERSION
ARG INSTALL_APEX
ARG ORDS_DEPLOYMENT_MODE=standalone

# Install EPEL based on OL version
RUN if [ "${OL_VERSION}" = "8" ]; then \
        dnf install -y oracle-epel-release-el8; \
    elif [ "${OL_VERSION}" = "9" ]; then \
        dnf install -y oracle-epel-release-el9; \
    elif [ "${OL_VERSION}" = "10" ]; then \
        dnf install -y oracle-epel-release-el10 || true; \
    fi

# Install runtime dependencies
RUN dnf install -y \
    curl \
    unzip \
    libaio \
    ca-certificates \
    bash \
    iputils \
    vim-minimal \
    nano \
    lsof \
    telnet \
    tcpdump \
    net-tools \
    htop \
    jq \
    openssl \
    git \
    procps-ng \
    nmap-ncat \
    file \
    && dnf clean all

# Install Oracle Instant Client with tools (includes loadjava for loading Java classes into Oracle DB)
# loadjava is required for uploading JAR files and Java sources to the database
# OL8/9: oracle-instantclient-release-el{8,9} provides versioned packages (e.g., oracle-instantclient19.28-basic)
# OL10: oracle-instantclient-release-26ai-el10 provides non-versioned packages (oracle-instantclient-basic)
RUN if [ "${OL_VERSION}" = "10" ]; then \
        dnf install -y oracle-instantclient-release-26ai-el10 && \
        dnf install -y oracle-instantclient-basic oracle-instantclient-sqlplus oracle-instantclient-tools; \
    else \
        dnf install -y oracle-instantclient-release-el${OL_VERSION} && \
        dnf install -y 'oracle-instantclient*-basic' 'oracle-instantclient*-sqlplus' 'oracle-instantclient*-tools'; \
    fi && \
    dnf clean all

# Set Oracle Instant Client environment for loadjava
# Path varies by version: 23 for older, 26 for 26ai
RUN IC_DIR=$(ls -d /usr/lib/oracle/*/client64 2>/dev/null | tail -1) && \
    echo "export ORACLE_HOME=${IC_DIR}" >> /etc/profile.d/oracle.sh && \
    echo "export LD_LIBRARY_PATH=${IC_DIR}/lib:\$LD_LIBRARY_PATH" >> /etc/profile.d/oracle.sh && \
    echo "export PATH=${IC_DIR}/bin:\$PATH" >> /etc/profile.d/oracle.sh

ENV ORACLE_HOME=/usr/lib/oracle/26/client64
ENV LD_LIBRARY_PATH=/usr/lib/oracle/26/client64/lib:$LD_LIBRARY_PATH
ENV PATH=/usr/lib/oracle/26/client64/bin:$PATH

# Install Java based on version argument
# OL10 requires Java 21, OL8/9 can use 17 or 21
RUN if [ "${JAVA_VERSION}" = "21" ]; then \
        dnf install -y java-21-openjdk java-21-openjdk-devel || \
        dnf install -y java-21-openjdk java-21-openjdk-devel --enablerepo="*"; \
    else \
        dnf install -y java-17-openjdk java-17-openjdk-devel; \
    fi

# Set Java environment dynamically
ENV JAVA_HOME=/usr/lib/jvm/java-${JAVA_VERSION}-openjdk
ENV PATH=$JAVA_HOME/bin:$PATH
ENV CLASSPATH="/opt/oracle/sqlcl/lib/*"

# Pass build arguments to runtime environment
ENV INSTALL_APEX=${INSTALL_APEX}
ENV ORDS_DEPLOYMENT_MODE=${ORDS_DEPLOYMENT_MODE}
ENV OL_VERSION=${OL_VERSION}
ENV JAVA_VERSION=${JAVA_VERSION}

# Copy from builder stage
COPY --from=baw-builder /usr/baw /usr/baw
COPY --from=baw-builder /opt/oracle /opt/oracle

# Set permissions for all scripts in runtime stage
RUN chmod +x /usr/baw/scripts/backbone/utils/*.sh && \
    chmod +x /usr/baw/scripts/cli/*.sh && \
    chmod +x /usr/baw/scripts/oracle/admin/*.sh && \
    chmod +x /usr/baw/scripts/oracle/mcp/*.sh && \
    chmod +x /usr/baw/scripts/oracle/apex/*.sh && \
    chmod +x /usr/baw/scripts/secrets/*.sh && \
    chmod +x /usr/baw/scripts/secrets/providers/*.sh && \
    chmod +x /usr/baw/scripts/setup/*.sh && \
    chmod +x /usr/baw/scripts/install-with-secrets.sh

# Create wrapper for SQLcl with dynamic Java path
RUN echo '#!/bin/bash' > /usr/local/bin/sql && \
    echo 'export LD_LIBRARY_PATH=/opt/oracle/instantclient:$LD_LIBRARY_PATH' >> /usr/local/bin/sql && \
    echo 'JAVA_VER=${JAVA_VERSION:-17}' >> /usr/local/bin/sql && \
    echo 'export JAVA_HOME=/usr/lib/jvm/java-${JAVA_VER}-openjdk' >> /usr/local/bin/sql && \
    echo 'export PATH="$JAVA_HOME/bin:$PATH"' >> /usr/local/bin/sql && \
    echo 'cd /opt/oracle/sqlcl/bin && exec ./sql "$@"' >> /usr/local/bin/sql && \
    chmod +x /usr/local/bin/sql

# Create bash-based health check script (ncat with SSL)
RUN echo '#!/bin/bash' > /usr/local/bin/health-server && \
    echo 'PORT=${HEALTH_PORT:-3000}' >> /usr/local/bin/health-server && \
    echo 'SSL_DIR="/opt/oracle/ssl"' >> /usr/local/bin/health-server && \
    echo 'echo "Health server starting on HTTPS port $PORT..."' >> /usr/local/bin/health-server && \
    echo 'while true; do' >> /usr/local/bin/health-server && \
    echo '  if [ -f "$SSL_DIR/server.crt" ] && [ -f "$SSL_DIR/server.key" ]; then' >> /usr/local/bin/health-server && \
    echo '    ncat -l -p $PORT --ssl --ssl-cert "$SSL_DIR/server.crt" --ssl-key "$SSL_DIR/server.key" -c "echo -e \"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\nOK\"" 2>/dev/null || sleep 1' >> /usr/local/bin/health-server && \
    echo '  else' >> /usr/local/bin/health-server && \
    echo '    echo "Waiting for SSL certificates..." && sleep 5' >> /usr/local/bin/health-server && \
    echo '  fi' >> /usr/local/bin/health-server && \
    echo 'done' >> /usr/local/bin/health-server && \
    chmod +x /usr/local/bin/health-server

# Symbolic links to Oracle tools and scripts
RUN ln -s /usr/baw/scripts/oracle/admin/download.sh /usr/local/bin/download-oracle-components

# -------------------------------------------- [CLI Tools]
RUN ln -s /usr/baw/scripts/cli/commands.sh /usr/local/bin/commands
RUN ln -s /usr/baw/scripts/cli/sqlplus-connect.sh /usr/local/bin/sqlplus
RUN ln -s /usr/baw/scripts/cli/sqlcl-connect.sh /usr/local/bin/sqlcl
RUN ln -s /usr/baw/scripts/cli/sqlcl-connect.sh /usr/local/bin/oracle

# -------------------------------------------- [Oracle APEX Tools]
RUN ln -s /usr/baw/scripts/oracle/admin/download-apex-standalone.sh /usr/local/bin/download-apex
RUN ln -s /usr/baw/scripts/oracle/apex/install.sh /usr/local/bin/install-apex
RUN ln -s /usr/baw/scripts/oracle/apex/uninstall.sh /usr/local/bin/uninstall-apex
RUN ln -s /usr/baw/scripts/oracle/apex/start.sh /usr/local/bin/start-apex
RUN ln -s /usr/baw/scripts/oracle/apex/stop.sh /usr/local/bin/stop-apex

# -------------------------------------------- [Software Install Tools]
RUN ln -s /usr/baw/scripts/oracle/admin/install-all.sh /usr/local/bin/install-all
RUN ln -s /usr/baw/scripts/oracle/admin/install-client.sh /usr/local/bin/install-client
RUN ln -s /usr/baw/scripts/oracle/admin/install-sqlplus.sh /usr/local/bin/install-sqlplus
RUN ln -s /usr/baw/scripts/oracle/admin/install-sqlcl.sh /usr/local/bin/install-sqlcl

# -------------------------------------------- [Admin & Diagnostics]
RUN ln -s /usr/baw/scripts/oracle/admin/healthcheck.sh /usr/local/bin/healthcheck

# -------------------------------------------- [SSL Tools]
RUN ln -s /usr/baw/scripts/oracle/admin/setup-ssl.sh /usr/local/bin/setup-ssl

# -------------------------------------------- [Tomcat Tools]
RUN ln -s /usr/baw/scripts/oracle/admin/setup-tomcat.sh /usr/local/bin/setup-tomcat

# -------------------------------------------- [Secret Management]
RUN ln -s /usr/baw/scripts/secrets/select-provider.sh /usr/local/bin/select-secrets-provider
RUN ln -s /usr/baw/scripts/secrets/validate-password.sh /usr/local/bin/validate-password
RUN ln -s /usr/baw/scripts/install-with-secrets.sh /usr/local/bin/install-with-secrets

# -------------------------------------------- [Secret Manager Setup]
RUN ln -s /usr/baw/scripts/setup/setup-bitwarden.sh /usr/local/bin/setup-bitwarden
RUN ln -s /usr/baw/scripts/setup/setup-infisical.sh /usr/local/bin/setup-infisical

# Create MCP configuration directory
RUN mkdir -p /root/.mcp

# Exposed ports (HTTPS only)
# Note: MCP uses stdio via docker exec, not a TCP port
EXPOSE 3000
EXPOSE 9443

# Healthcheck (HTTPS only)
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -fsk https://localhost:3000/health || exit 1

WORKDIR /usr/baw/app

# Use startup script to handle initialization
CMD ["/usr/baw/scripts/build/startup.sh"]

# ============================================
# Build metadata labels
# ============================================
LABEL org.opencontainers.image.title="Oracle APEX Server"
LABEL org.opencontainers.image.description="Production-ready Oracle APEX/ORDS server"
LABEL org.opencontainers.image.vendor="BAW Oracle APEX Dev"
LABEL org.opencontainers.image.version="1.2.0"
LABEL com.oracle.linux.version="${OL_VERSION}"
LABEL com.oracle.java.version="${JAVA_VERSION}"
LABEL com.oracle.ords.mode="${ORDS_DEPLOYMENT_MODE}"
