obj-m += st7701p_pisugar.o

ifneq ($(shell grep -l -w prepare_prev_first $(srctree)/include/drm/drm_panel.h 2>/dev/null),)
ccflags-y += -DWHISPLAY_HAS_PREPARE_PREV_FIRST
endif

KDIR ?= /lib/modules/$(shell uname -r)/build
PWD := $(shell pwd)

all:
	$(MAKE) -C $(KDIR) M=$(PWD) modules

clean:
	$(MAKE) -C $(KDIR) M=$(PWD) clean
