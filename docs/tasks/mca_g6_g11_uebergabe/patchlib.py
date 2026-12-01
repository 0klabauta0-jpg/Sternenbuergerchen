# -*- coding: utf-8 -*-
import io, re, sys

class Src:
    def __init__(self, path):
        self.path = path
        self.lines = io.open(path, encoding='utf-8', newline='').read().split('\n')
        self.crlf = any(l.endswith('\r') for l in self.lines[:50])
        if self.crlf:
            self.lines = [l[:-1] if l.endswith('\r') else l for l in self.lines]
        self.log = []

    def save(self, path=None):
        nl = '\r\n' if self.crlf else '\n'
        io.open(path or self.path, 'w', encoding='utf-8', newline='').write(nl.join(self.lines))

    @staticmethod
    def indent_of(line):
        return line[:len(line) - len(line.lstrip('\t'))]

    def find_block(self, old):
        """old: list of stripped lines; returns list of start indexes where consecutive lines match (stripped)."""
        hits = []
        n = len(old)
        for i in range(len(self.lines) - n + 1):
            if self.lines[i].strip() == old[0]:
                if all(self.lines[i + k].strip() == old[k] for k in range(n)):
                    hits.append(i)
        return hits

    def rep_block(self, old, new, expect=1, tag=''):
        """Replace consecutive lines (compared stripped) by new lines. New lines use '\t' prefixes relative to the
        indentation of the first old line."""
        if isinstance(old, str): old = [l.strip() for l in old.strip('\n').split('\n')]
        if isinstance(new, str): new = new.strip('\n').split('\n') if new != '' else []
        hits = self.find_block(old)
        if expect is not None and len(hits) != expect:
            raise SystemExit('BLOCK %s: erwartet %s Treffer, gefunden %d: %r' % (tag, expect, len(hits), old[:2]))
        for i in reversed(hits):
            ind = self.indent_of(self.lines[i])
            self.lines[i:i + len(old)] = [(ind + l) if l.strip() else '' for l in new]
        self.log.append((tag, len(hits)))
        return len(hits)

    def sub(self, pattern, repl, expect=None, tag='', skip_comment=True):
        """Regex on each line (code part). Returns count of substitutions."""
        rx = re.compile(pattern)
        total = 0
        for i, l in enumerate(self.lines):
            if skip_comment and l.lstrip().startswith('#'):
                continue
            nl, c = rx.subn(repl, l)
            if c:
                self.lines[i] = nl
                total += c
        if expect is not None and total != expect:
            raise SystemExit('SUB %s: erwartet %s, gefunden %d: %s' % (tag, expect, total, pattern))
        self.log.append((tag or pattern, total))
        return total

    def count(self, pattern, skip_comment=True):
        rx = re.compile(pattern)
        return [(i + 1, l.strip()) for i, l in enumerate(self.lines) if rx.search(l) and not (skip_comment and l.lstrip().startswith('#'))]

TOK = r'(?<![\w."])%s(?!\w)'
