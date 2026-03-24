PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
SHAREDIR ?= $(PREFIX)/share/ml4w-hyprland-settings

install:
	@echo "Installing ml4w-hyprland-settings to $(PREFIX)..."
	
	# Install main executable
	install -d $(BINDIR)
	install -m 755 bin/ml4w-hyprland-settings $(BINDIR)/
	
	# Install library files and schema
	install -d $(SHAREDIR)
	install -m 644 lib/hyprland_schema.json $(SHAREDIR)/
	install -m 755 lib/hydrate.sh $(SHAREDIR)/
	install -m 755 lib/generate_schema.py $(SHAREDIR)/
	
	@echo "Installation complete!"
	@echo "Make sure $(BINDIR) is in your PATH."
	@echo "Run 'ml4w-hyprland-settings' to start the application."

uninstall:
	@echo "Uninstalling ml4w-hyprland-settings..."
	rm -f $(BINDIR)/ml4w-hyprland-settings
	rm -rf $(SHAREDIR)
	@echo "Uninstallation complete!"