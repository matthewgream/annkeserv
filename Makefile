##

TARGET=annkeserv
HOSTNAME:=$(shell hostname)
CFG_SRC:=$(if $(wildcard $(TARGET).$(HOSTNAME).cfg),$(TARGET).$(HOSTNAME).cfg,$(TARGET).cfg)

##

all: check

check: $(TARGET)
	node --check $(TARGET)
	@echo "syntax OK"
format:
	prettier --write $(TARGET)
# runs it in the foreground from here, on the configured port
test: $(TARGET)
	./$(TARGET) $(CFG_SRC)

.PHONY: all check format test

##

INSTALL=annkeserv
DIR_INSTALL=/usr/local/bin
DIR_SHARE=/usr/local/share/$(INSTALL)
DIR_DEFAULT=/etc/default
DIR_SYSTEMD=/etc/systemd/system
define install_service_systemd
	-systemctl stop $(2) 2>/dev/null || true
	-systemctl disable $(2) 2>/dev/null || true
	install -m 644 $(1).service $(DIR_SYSTEMD)/$(2).service
	systemctl daemon-reload
	systemctl enable $(2)
	systemctl start $(2) || echo "Warning: Failed to start $(2)"
endef
install_target: $(TARGET)
	install -m 755 $(TARGET) $(DIR_INSTALL)/$(INSTALL)
# manifest icons, served unauthenticated so the home-screen install works
install_pwa: pwa/icon-192.png pwa/icon-512.png pwa/icon-maskable-512.png
	install -d $(DIR_SHARE)
	install -m 644 $^ $(DIR_SHARE)
# 600: it holds the password
install_default: $(CFG_SRC)
	@echo "installing config from $(CFG_SRC)"
	install -m 600 $(CFG_SRC) $(DIR_DEFAULT)/$(INSTALL)
install_storage: $(TARGET)-storage.service
	$(call install_service_systemd,$(TARGET)-storage,$(INSTALL)-storage)
# all that it may write: the folders the admin's screens and marks to keep go in, when the config has them (screens=, kept=)
install_screens: $(CFG_SRC)
	install -d $(DIR_SYSTEMD)/$(INSTALL).service.d
	{ echo '[Service]'; sed -n 's/^\(screens\|kept\)=\(..*\)/ReadWritePaths=-\2/p' $(CFG_SRC); } > $(DIR_SYSTEMD)/$(INSTALL).service.d/screens.conf
install_service: $(TARGET).service install_screens
	$(call install_service_systemd,$(TARGET),$(INSTALL))
install: check install_target install_pwa install_default install_storage install_service
restart:
	systemctl restart $(INSTALL)
status:
	@systemctl --no-pager --lines=0 status $(INSTALL) || true
	@journalctl -u $(INSTALL) -n 10 --no-pager -o cat
.PHONY: install install_target install_pwa install_default install_storage install_screens install_service
.PHONY: restart status

##
