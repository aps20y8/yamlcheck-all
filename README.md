# yamlcheck-all

A small shell checker for YAML files in a repository. It scans `.yml` and `.yaml` files, flags tabs, odd indentation, CRLF endings, and mapping keys missing a space after the colon.

```sh
bin/yamlcheck --root .
```

Use `--list` to print the files that would be checked and `--quiet` to print only failures. Rules live in `config/yamlcheck.toml`; tests run with `tests/run-tests.sh`.
