# Anyam templates

This directory contains project-generation assets shared by Anyam generators.

```text
template/
  flutter/
    basic/
      template.json
      *.tmpl
  react/
  html_canvas/
```

A template lives at `<platform>/<template-id>/`. Mustache source files use
the `.tmpl` suffix; rendering removes that suffix from the output path.
`template.json` is metadata for catalogs and future UI discovery and is not
copied into generated projects.

To add a template, create a named directory, add a manifest and source files,
then add renderer tests. Keep template contents here rather than embedding
large source strings in generator packages.
