CC      ?= gcc
CFLAGS  := -std=c99 -Wall -Wextra -Werror -O2 -Iinc
LDFLAGS := -lm

SRCS    := src/charger_adc.c src/charger_pi.c src/charger_fsm.c tests/test_charger_fsm.c
TARGET  := test_charger

.PHONY: all test clean

all: test

test:
	$(CC) $(CFLAGS) $(SRCS) $(LDFLAGS) -o $(TARGET)
	./$(TARGET)

clean:
	rm -f $(TARGET) $(TARGET).exe
