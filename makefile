# Compiler
OCAMLC = ocamlc
SRC    = src
NAME   = ft_ality

SOURCES = \
	$(SRC)/types.ml \
	$(SRC)/keymap_auto.ml \
	$(SRC)/keymap.ml \
	$(SRC)/grammar.ml \
	$(SRC)/engine.ml \
	$(SRC)/main.ml

OBJS = $(SOURCES:.ml=.cmo)

.PHONY: all clean re run status

all: $(NAME)

# .ml -> .cmo
$(SRC)/%.cmo: $(SRC)/%.ml
	@echo "Compiling $<..."
	@$(OCAMLC) -I $(SRC) -c $<

# Linken
$(NAME): $(OBJS)
	@echo "Linking $@..."
	@$(OCAMLC) -I $(SRC) -o $@ $(OBJS)

# Status: nur sinnvoll, wenn NICHTS gebaut wurde
status:
	@if [ -z "`find $(SRC) -name '*.ml' -newer $(NAME) 2>/dev/null`" ]; then \
	  echo "✅ Nothing new to compile, everything is up to date."; \
	else \
	  echo "ℹ️  Some sources are newer than $(NAME). Run 'make'."; \
	fi

run: $(NAME)
	./$(NAME) grammars/learning.gmr

clean:
	rm -f $(SRC)/*.cmo $(SRC)/*.cmi $(SRC)/*.cmx $(SRC)/*.o $(NAME)

re: clean all
