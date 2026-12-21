///|
#derive(Eq, Debug)
enum TokenKind {
  Colon
  Pipe
  Dash
  LBracket
  RBracket
  LParen
  RParen
  Comma
  At
  Star
  EqEq
  Le
  Ge
  Ident(String)
  Number(Double)
  Eof
}

///|
#derive(Debug)
struct Token {
  kind : TokenKind
  span : Span
}

///|
fn is_ident_start(ch : UInt16) -> Bool {
  (ch >= 'a'.to_int().to_uint16() && ch <= 'z'.to_int().to_uint16()) ||
  (ch >= 'A'.to_int().to_uint16() && ch <= 'Z'.to_int().to_uint16()) ||
  ch == '_'.to_int().to_uint16()
}

///|
fn is_ident_cont(ch : UInt16) -> Bool {
  is_ident_start(ch) ||
  (ch >= '0'.to_int().to_uint16() && ch <= '9'.to_int().to_uint16())
}

///|
fn is_digit(ch : UInt16) -> Bool {
  ch >= '0'.to_int().to_uint16() && ch <= '9'.to_int().to_uint16()
}

///|
fn is_space(ch : UInt16) -> Bool {
  ch == ' '.to_int().to_uint16() ||
  ch == '\t'.to_int().to_uint16() ||
  ch == '\r'.to_int().to_uint16() ||
  ch == '\n'.to_int().to_uint16()
}

///|
fn parse_decimal(s : String, span : Span) -> Double raise VflError {
  let mut int_part = 0.0
  let mut frac_part = 0.0
  let mut frac_div = 1.0
  let mut seen_dot = false
  let mut digits = 0
  for i = 0; i < s.length(); i = i + 1 {
    let ch = s[i]
    if ch == '.'.to_int().to_uint16() {
      if seen_dot {
        raise VflError::InvalidNumber(span, "multiple decimal points in '\{s}'")
      }
      seen_dot = true
    } else if is_digit(ch) {
      let d = (ch.to_int() - '0'.to_int()).to_double()
      digits = digits + 1
      if seen_dot {
        frac_div = frac_div * 10.0
        frac_part = frac_part + d / frac_div
      } else {
        int_part = int_part * 10.0 + d
      }
    } else {
      raise VflError::InvalidNumber(span, "invalid number literal '\{s}'")
    }
  }
  if digits == 0 {
    raise VflError::InvalidNumber(span, "empty number literal '\{s}'")
  }
  int_part + frac_part
}

///|
fn lex_vfl(input : String) -> Array[Token] raise VflError {
  let tokens : Array[Token] = []
  let len = input.length()
  let mut i = 0
  while i < len {
    let ch = input[i]
    if is_space(ch) {
      i = i + 1
      continue
    }
    let start = i
    if ch == ':'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::Colon, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '|'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::Pipe, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '-'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::Dash, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '['.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::LBracket, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == ']'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::RBracket, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '('.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::LParen, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == ')'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::RParen, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == ','.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::Comma, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '@'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::At, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '*'.to_int().to_uint16() {
      tokens.push({ kind: TokenKind::Star, span: { start, end: i + 1, }, })
      i = i + 1
    } else if ch == '='.to_int().to_uint16() {
      if i + 1 < len && input[i + 1] == '='.to_int().to_uint16() {
        tokens.push({ kind: TokenKind::EqEq, span: { start, end: i + 2, }, })
        i = i + 2
      } else {
        raise VflError::UnexpectedChar(
          { start, end: i + 1, },
          "expected '==' after '='",
        )
      }
    } else if ch == '<'.to_int().to_uint16() {
      if i + 1 < len && input[i + 1] == '='.to_int().to_uint16() {
        tokens.push({ kind: TokenKind::Le, span: { start, end: i + 2, }, })
        i = i + 2
      } else {
        raise VflError::UnexpectedChar(
          { start, end: i + 1, },
          "expected '<=' after '<'",
        )
      }
    } else if ch == '>'.to_int().to_uint16() {
      if i + 1 < len && input[i + 1] == '='.to_int().to_uint16() {
        tokens.push({ kind: TokenKind::Ge, span: { start, end: i + 2, }, })
        i = i + 2
      } else {
        raise VflError::UnexpectedChar(
          { start, end: i + 1, },
          "expected '>=' after '>'",
        )
      }
    } else if is_digit(ch) {
      let mut j = i + 1
      while j < len &&
            (is_digit(input[j]) || input[j] == '.'.to_int().to_uint16()) {
        j = j + 1
      }
      let slice = input.clamped_view(start~, end=j).to_owned()
      let span : Span = { start, end: j, }
      let num = parse_decimal(slice, span)
      tokens.push({ kind: TokenKind::Number(num), span, })
      i = j
    } else if is_ident_start(ch) {
      let mut j = i + 1
      while j < len && is_ident_cont(input[j]) {
        j = j + 1
      }
      let slice = input.clamped_view(start~, end=j).to_owned()
      tokens.push({ kind: TokenKind::Ident(slice), span: { start, end: j, }, })
      i = j
    } else {
      raise VflError::UnexpectedChar(
        { start, end: i + 1, },
        "unexpected character in VFL",
      )
    }
  }
  tokens.push({ kind: TokenKind::Eof, span: { start: len, end: len, }, })
  tokens
}
