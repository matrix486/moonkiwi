///|
priv struct Parser {
  tokens : Array[Token]
  mut pos : Int32
}

///|
fn Parser::new(tokens : Array[Token]) -> Parser {
  { tokens, pos: 0, }
}

///|
fn Parser::peek(self : Parser) -> Token {
  self.tokens[self.pos]
}

///|
fn Parser::peek_at(self : Parser, offset : Int32) -> Token {
  let idx = self.pos + offset
  if idx < self.tokens.length() {
    self.tokens[idx]
  } else {
    self.tokens[self.tokens.length() - 1]
  }
}

///|
fn Parser::advance(self : Parser) -> Token {
  let tok = self.tokens[self.pos]
  if self.pos + 1 < self.tokens.length() {
    self.pos = self.pos + 1
  }
  tok
}

///|
fn Parser::expect(
  self : Parser,
  expected : TokenKind,
  msg : String,
) -> Token raise VflError {
  let tok = self.peek()
  if tok.kind == expected {
    self.advance()
  } else {
    raise VflError::UnexpectedToken(tok.span, msg)
  }
}

///|
fn Parser::parse_priority(self : Parser) -> Double raise VflError {
  let _ = self.expect(TokenKind::At, "expected '@' before priority")
  let tok = self.advance()
  match tok.kind {
    TokenKind::Number(p) =>
      if p <= 0.0 || p > 1000.0 {
        raise VflError::InvalidPriority(tok.span, p)
      } else {
        p
      }
    TokenKind::Ident(name) =>
      match name {
        "required" | "REQUIRED" => PRIORITY_REQUIRED
        "high" | "HIGH" | "strong" | "STRONG" => PRIORITY_HIGH
        "medium" | "MEDIUM" => PRIORITY_MEDIUM
        "low" | "LOW" | "weak" | "WEAK" => PRIORITY_LOW
        _ =>
          raise VflError::UnexpectedToken(
            tok.span,
            "unknown named priority '@\{name}'",
          )
      }
    _ =>
      raise VflError::UnexpectedToken(
        tok.span,
        "expected numeric (1..1000) or named priority after '@'",
      )
  }
}

///|
fn Parser::parse_predicate(
  self : Parser,
  allow_view_ref : Bool,
) -> Predicate raise VflError {
  let start = self.peek().span.start
  let op = match self.peek().kind {
    TokenKind::EqEq => {
      let _ = self.advance()
      RelOp::Eq
    }
    TokenKind::Le => {
      let _ = self.advance()
      RelOp::Le
    }
    TokenKind::Ge => {
      let _ = self.advance()
      RelOp::Ge
    }
    _ => RelOp::Eq
  }

  // Optional unary minus for negative numeric offsets inside predicates
  let neg = match self.peek().kind {
    TokenKind::Dash => {
      let _ = self.advance()
      true
    }
    _ => false
  }

  let tok = self.advance()
  let target : ValueRef = match tok.kind {
    TokenKind::Number(n) => ValueRef::Number(if neg { -n } else { n })
    TokenKind::Ident(name) =>
      if neg {
        raise VflError::UnexpectedToken(
          tok.span,
          "cannot negate identifier '\{name}' directly in VFL predicate",
        )
      } else if self.peek().kind == TokenKind::Star {
        if !allow_view_ref {
          raise VflError::UnexpectedToken(
            tok.span,
            "view multiplier '*factor' is only valid inside view size predicates",
          )
        }
        let _ = self.advance()
        let mul_tok = self.advance()
        match mul_tok.kind {
          TokenKind::Number(mult) => ValueRef::ViewRef(name, mult)
          _ =>
            raise VflError::UnexpectedToken(
              mul_tok.span,
              "expected numeric multiplier after '*'",
            )
        }
        // Disambiguation between metric and view reference happens in compiler (metrics map checked first)
      } else if allow_view_ref {
        ValueRef::ViewRef(name, 1.0)
      } else {
        ValueRef::Metric(name)
      }
    _ =>
      raise VflError::UnexpectedToken(
        tok.span,
        "expected number, metric, or view name in predicate",
      )
  }

  let priority = if self.peek().kind == TokenKind::At {
    self.parse_priority()
  } else {
    PRIORITY_REQUIRED
  }
  let end = self.tokens[self.pos - 1].span.end
  { op, target, priority, span: { start, end, }, }
}

///|
fn Parser::parse_predicate_list(
  self : Parser,
  allow_view_ref : Bool,
) -> Array[Predicate] raise VflError {
  let _ = self.expect(TokenKind::LParen, "expected '('")
  let preds : Array[Predicate] = []
  preds.push(self.parse_predicate(allow_view_ref))
  while self.peek().kind == TokenKind::Comma {
    let _ = self.advance()
    preds.push(self.parse_predicate(allow_view_ref))
  }
  let _ = self.expect(TokenKind::RParen, "expected ')' to close predicate list")
  preds
}

///|
fn Parser::parse_connection(self : Parser) -> Connection raise VflError {
  if self.peek().kind != TokenKind::Dash {
    return Connection::Flush
  }
  let _ = self.advance() // consume leading '-'
  match self.peek().kind {
    // Standard spacing: `-` followed immediately by `[` or `|`
    TokenKind::LBracket | TokenKind::Pipe => Connection::Standard
    // Numeric shortcut: `-12-`
    TokenKind::Number(n) => {
      let tok = self.advance()
      let _ = self.expect(
        TokenKind::Dash,
        "expected trailing '-' after numeric spacing",
      )
      Connection::Predicates([
        {
          op: RelOp::Eq,
          target: ValueRef::Number(n),
          priority: PRIORITY_REQUIRED,
          span: tok.span,
        },
      ])
    }
    // Metric shortcut: `-margin-`
    TokenKind::Ident(metric_name) => {
      let tok = self.advance()
      let _ = self.expect(
        TokenKind::Dash,
        "expected trailing '-' after metric spacing '\{metric_name}'",
      )
      Connection::Predicates([
        {
          op: RelOp::Eq,
          target: ValueRef::Metric(metric_name),
          priority: PRIORITY_REQUIRED,
          span: tok.span,
        },
      ])
    }
    // Predicate list spacing: `-(>=8,<=24@750)-`
    TokenKind::LParen => {
      let preds = self.parse_predicate_list(false)
      let _ = self.expect(
        TokenKind::Dash,
        "expected trailing '-' after spacing predicate '(...)'",
      )
      Connection::Predicates(preds)
    }
    _ =>
      raise VflError::UnexpectedToken(
        self.peek().span,
        "expected '[', '|', number, metric, or '(' after '-'",
      )
  }
}

///|
fn Parser::parse_view(self : Parser) -> ViewClause raise VflError {
  let lbr = self.expect(TokenKind::LBracket, "expected '[' to start view")
  let name_tok = self.advance()
  let name = match name_tok.kind {
    TokenKind::Ident(s) => s
    _ =>
      raise VflError::UnexpectedToken(
        name_tok.span,
        "expected view identifier inside '[...]'",
      )
  }
  let predicates = if self.peek().kind == TokenKind::LParen {
    self.parse_predicate_list(true)
  } else {
    []
  }
  let rbr = self.expect(
    TokenKind::RBracket,
    "expected ']' to close view '\{name}'",
  )
  { name, predicates, span: { start: lbr.span.start, end: rbr.span.end, }, }
}

///|
/// Parses an Apple AutoLayout Visual Format Language (VFL) rule string into a `VflRule` AST.
pub fn parse_vfl(input : String) -> VflRule raise VflError {
  let tokens = lex_vfl(input)
  if tokens.length() <= 1 {
    raise VflError::EmptyFormat("VFL format string is empty.")
  }
  let p = Parser::new(tokens)

  // Optional orientation prefix: `H:`, `V:`, or extended `HV:`
  let orientation = match (p.peek().kind, p.peek_at(1).kind) {
    (TokenKind::Ident("H"), TokenKind::Colon) => {
      let _ = p.advance()
      let _ = p.advance()
      Orientation::Horizontal
    }
    (TokenKind::Ident("V"), TokenKind::Colon) => {
      let _ = p.advance()
      let _ = p.advance()
      Orientation::Vertical
    }
    (TokenKind::Ident("HV"), TokenKind::Colon) => {
      let _ = p.advance()
      let _ = p.advance()
      Orientation::Both
    }
    (TokenKind::Ident(bad), TokenKind::Colon) =>
      raise VflError::UnexpectedToken(
        p.peek().span,
        "unknown orientation '\{bad}:' (expected 'H:', 'V:', or 'HV:')",
      )
    _ => Orientation::Horizontal
  }

  let mut leading_superview = false
  let mut leading_conn : Connection? = None
  if p.peek().kind == TokenKind::Pipe {
    leading_superview = true
    let _ = p.advance()
    leading_conn = Some(p.parse_connection())
  }

  let items : Array[(ViewClause, Connection?)] = []
  let mut trailing_superview = false

  if p.peek().kind != TokenKind::LBracket {
    raise VflError::UnexpectedToken(
      p.peek().span,
      "VFL rule must contain at least one view '[name]'",
    )
  }

  while true {
    let view = p.parse_view()
    match p.peek().kind {
      TokenKind::Eof => {
        items.push((view, None))
        break
      }
      TokenKind::Pipe => {
        items.push((view, Some(Connection::Flush)))
        let _ = p.advance()
        trailing_superview = true
        break
      }
      TokenKind::LBracket => items.push((view, Some(Connection::Flush)))
      TokenKind::Dash => {
        let conn = p.parse_connection()
        if p.peek().kind == TokenKind::Pipe {
          items.push((view, Some(conn)))
          let _ = p.advance()
          trailing_superview = true
          break
        } else if p.peek().kind == TokenKind::LBracket {
          items.push((view, Some(conn)))
        } else {
          raise VflError::UnexpectedToken(
            p.peek().span,
            "dangling connection: expected '[view]' or '|' after spacing",
          )
        }
      }
      _ =>
        raise VflError::UnexpectedToken(
          p.peek().span,
          "unexpected token after view '[\{view.name}]'",
        )
    }
  }

  if p.peek().kind != TokenKind::Eof {
    raise VflError::UnexpectedToken(
      p.peek().span,
      "unexpected trailing tokens after end of VFL rule",
    )
  }

  {
    orientation,
    leading_superview,
    leading_conn,
    items,
    trailing_superview,
    raw: input,
  }
}
