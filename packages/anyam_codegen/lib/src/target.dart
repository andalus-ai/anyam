class Target {
  const Target(this.templates, this.indent,
      {this.emptyBody = '', this.indentBody = false});
  final Map<String, String> templates;
  final String indent, emptyBody;
  final bool indentBody;
}
