# Copyright (c) TOLOSAT 2026
# SPDX-License-Identifier: Apache-2.0

# Principal Makefile

##############################################
################ CONFIGURATION ###############
##############################################

# Software Version
MAJOR = 1
MINOR = 0
PATCH = 2

##############################################
################### MAKE #####################
##############################################

.PHONY : all clean

all : build

clean : build-clean

include gen/configuration.mk
include gen/build.mk
include gen/upload.mk
include gen/verification.mk
include gen/help.mk

print-%:
	@printf '%s = %s\n' '$*' '$($*)'

##############################################
################## COLORS ####################
##############################################

# Colors for terminal output
ANSI_ESCAPE := $(shell printf '\033')
GREEN = $(ANSI_ESCAPE)[92m
YELLOW = $(ANSI_ESCAPE)[93m
RED = $(ANSI_ESCAPE)[91m
BLUE = $(ANSI_ESCAPE)[94m

# Fonts settings
BOLD = $(ANSI_ESCAPE)[1m
NORMAL = $(ANSI_ESCAPE)[0m
ITALIC = $(ANSI_ESCAPE)[3m
UNDERLINE = $(ANSI_ESCAPE)[4m

# Reset effect
RESET = $(ANSI_ESCAPE)[0m
