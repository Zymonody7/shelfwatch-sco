FROM containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3

USER root
RUN mkdir -p /home/irisowner/shelfwatch/src /home/irisowner/shelfwatch/data
COPY src /home/irisowner/shelfwatch/src
COPY data /home/irisowner/shelfwatch/data
COPY scripts/bootstrap.sh /home/irisowner/shelfwatch/bootstrap.sh
RUN chmod +x /home/irisowner/shelfwatch/bootstrap.sh && \
    chown -R irisowner:irisowner /home/irisowner/shelfwatch

USER irisowner
