(() => {
  "use strict";

  const ERRORS = new Set(["#REF!", "#DIV/0!", "#VALUE!", "#NAME?", "#N/A", "#CIRC!", "#NUM!", "#ERROR!"]);

  class CalcError extends Error {
    constructor(code) {
      super(code);
      this.code = code;
    }
  }

  function isErr(v) {
    return typeof v === "string" && ERRORS.has(v);
  }

  function colToIdx(col) {
    let n = 0;
    const u = String(col).toUpperCase();
    for (let i = 0; i < u.length; i++) {
      n = n * 26 + (u.charCodeAt(i) - 64);
    }
    return n - 1;
  }

  function idxToCol(idx) {
    let s = "";
    let n = idx + 1;
    while (n > 0) {
      const rem = (n - 1) % 26;
      s = String.fromCharCode(65 + rem) + s;
      n = Math.floor((n - 1) / 26);
    }
    return s;
  }

  function parseCellRef(ref) {
    const m = /^\$?([A-Za-z]+)\$?(\d+)$/.exec(String(ref).trim());
    if (!m) return null;
    return { col: colToIdx(m[1]), row: parseInt(m[2], 10) - 1 };
  }

  function shiftFormulaRefs(formula, dCol, dRow) {
    if (!String(formula).startsWith("=")) return formula;
    return String(formula).replace(
      /(?:'[^']+'!|[A-Za-z0-9_]+!)?(\$?)([A-Za-z]{1,3})(\$?)(\d+)/g,
      (full, absC, colStr, absR, rowStr) => {
        const prefixMatch = /^((?:'[^']+'!|[A-Za-z0-9_]+!))/.exec(full);
        const prefix = prefixMatch ? prefixMatch[1] : "";
        const c = absC ? colToIdx(colStr) : Math.max(0, colToIdx(colStr) + dCol);
        const r = absR ? parseInt(rowStr, 10) - 1 : Math.max(0, parseInt(rowStr, 10) - 1 + dRow);
        return `${prefix}${absC}${idxToCol(c)}${absR}${r + 1}`;
      }
    );
  }

  function toNum(v) {
    if (isErr(v)) throw new CalcError(v);
    if (typeof v === "number") return v;
    if (typeof v === "boolean") return v ? 1 : 0;
    if (v === "" || v === null || v === undefined) return 0;
    const s = String(v).trim().replace(/,/g, "");
    if (s.endsWith("%")) {
      const p = Number(s.slice(0, -1));
      if (!Number.isNaN(p)) return p / 100;
    }
    const n = Number(s);
    if (Number.isNaN(n)) throw new CalcError("#VALUE!");
    return n;
  }

  function toBool(v) {
    if (isErr(v)) throw new CalcError(v);
    if (typeof v === "boolean") return v;
    if (typeof v === "number") return v !== 0;
    const u = String(v).trim().toUpperCase();
    if (u === "TRUE" || u === "VERDADERO") return true;
    if (u === "FALSE" || u === "FALSO" || u === "") return false;
    throw new CalcError("#VALUE!");
  }

  function toStr(v) {
    if (isErr(v)) throw new CalcError(v);
    if (v === null || v === undefined) return "";
    if (typeof v === "boolean") return v ? "TRUE" : "FALSE";
    return String(v);
  }

  // Excel serial date helpers (epoch 1899-12-30)
  const MS_PER_DAY = 86400000;
  const EXCEL_EPOCH = Date.UTC(1899, 11, 30);

  function dateToSerial(d) {
    return (Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) - EXCEL_EPOCH) / MS_PER_DAY;
  }

  function serialToDate(serial) {
    const ms = EXCEL_EPOCH + Math.floor(serial) * MS_PER_DAY;
    const d = new Date(ms);
    return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate());
  }

  function matchCriteria(val, criteria) {
    const cStr = String(criteria ?? "");
    const opMatch = /^(<=|>=|<>|<|>|=)(.*)$/.exec(cStr);
    if (opMatch) {
      const op = opMatch[1];
      const rhsRaw = opMatch[2].trim();
      const rhsNum = Number(rhsRaw);
      const valNum = Number(val);
      const bothNum = rhsRaw !== "" && val !== "" && !Number.isNaN(rhsNum) && !Number.isNaN(valNum);
      if (bothNum) {
        if (op === "=") return valNum === rhsNum;
        if (op === "<>") return valNum !== rhsNum;
        if (op === "<") return valNum < rhsNum;
        if (op === "<=") return valNum <= rhsNum;
        if (op === ">") return valNum > rhsNum;
        if (op === ">=") return valNum >= rhsNum;
      } else {
        const a = String(val ?? "").toLowerCase();
        const b = rhsRaw.toLowerCase();
        if (op === "=") return a === b;
        if (op === "<>") return a !== b;
        if (op === "<") return a < b;
        if (op === "<=") return a <= b;
        if (op === ">") return a > b;
        if (op === ">=") return a >= b;
      }
    }
    if (cStr.includes("*") || cStr.includes("?")) {
      const esc = cStr.replace(/[.+^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*").replace(/\?/g, ".");
      return new RegExp(`^${esc}$`, "i").test(String(val ?? ""));
    }
    if (cStr !== "" && val !== "" && !Number.isNaN(Number(cStr)) && !Number.isNaN(Number(val))) {
      return Number(val) === Number(cStr);
    }
    return String(val ?? "").toLowerCase() === cStr.toLowerCase();
  }

  // ======================== TOKENIZER & PARSER ========================

  function tokenize(expr) {
    const tokens = [];
    let i = 0;
    const len = expr.length;

    while (i < len) {
      const ch = expr[i];
      if (/\s/.test(ch)) {
        i++;
        continue;
      }
      if (ch === '"') {
        let s = "";
        i++;
        while (i < len) {
          if (expr[i] === '"' && expr[i + 1] === '"') {
            s += '"';
            i += 2;
          } else if (expr[i] === '"') {
            i++;
            break;
          } else {
            s += expr[i++];
          }
        }
        tokens.push({ type: "str", value: s });
        continue;
      }
      if (ch === "'") {
        // Quoted sheet name e.g. 'Ventas 2026'!A1
        let s = "";
        i++;
        while (i < len && expr[i] !== "'") s += expr[i++];
        if (expr[i] === "'") i++;
        if (expr[i] === "!") {
          i++;
          tokens.push({ type: "sheet", value: s });
          continue;
        }
        tokens.push({ type: "ident", value: s });
        continue;
      }
      if (/[0-9]/.test(ch) || (ch === "." && /[0-9]/.test(expr[i + 1] || ""))) {
        const m = /^\d+(?:\.\d+)?(?:[eE][+-]?\d+)?/.exec(expr.slice(i));
        tokens.push({ type: "num", value: Number(m[0]) });
        i += m[0].length;
        continue;
      }
      const two = expr.slice(i, i + 2);
      if (two === "<=" || two === ">=" || two === "<>") {
        tokens.push({ type: "op", value: two });
        i += 2;
        continue;
      }
      if ("+-*/^&=<>%:(),;".includes(ch)) {
        const type = ch === "(" ? "lparen" : ch === ")" ? "rparen" : (ch === "," || ch === ";") ? "comma" : ch === ":" ? "colon" : "op";
        tokens.push({ type, value: ch });
        i++;
        continue;
      }
      if (/[A-Za-z_$\u00C0-\u024F]/.test(ch)) {
        const m = /^[A-Za-z0-9_.$\u00C0-\u024F]+/.exec(expr.slice(i));
        const word = m[0];
        i += word.length;
        if (expr[i] === "!") {
          i++;
          tokens.push({ type: "sheet", value: word });
        } else {
          tokens.push({ type: "ident", value: word });
        }
        continue;
      }
      throw new CalcError("#ERROR!");
    }
    return tokens;
  }

  function parseFormula(expr) {
    const tokens = tokenize(expr);
    let pos = 0;
    const peek = () => tokens[pos] || null;
    const next = () => tokens[pos++] || null;

    function parseCompare() {
      let left = parseConcat();
      while (peek() && peek().type === "op" && ["=", "<>", "<", "<=", ">", ">="].includes(peek().value)) {
        const op = next().value;
        const right = parseConcat();
        left = { type: "binop", op, left, right };
      }
      return left;
    }

    function parseConcat() {
      let left = parseAdd();
      while (peek() && peek().type === "op" && peek().value === "&") {
        next();
        left = { type: "binop", op: "&", left, right: parseAdd() };
      }
      return left;
    }

    function parseAdd() {
      let left = parseMul();
      while (peek() && peek().type === "op" && (peek().value === "+" || peek().value === "-")) {
        const op = next().value;
        left = { type: "binop", op, left, right: parseMul() };
      }
      return left;
    }

    function parseMul() {
      let left = parsePow();
      while (peek() && peek().type === "op" && (peek().value === "*" || peek().value === "/")) {
        const op = next().value;
        left = { type: "binop", op, left, right: parsePow() };
      }
      return left;
    }

    function parsePow() {
      let left = parseUnary();
      while (peek() && peek().type === "op" && peek().value === "^") {
        next();
        left = { type: "binop", op: "^", left, right: parseUnary() };
      }
      return left;
    }

    function parseUnary() {
      if (peek() && peek().type === "op" && (peek().value === "-" || peek().value === "+")) {
        const op = next().value;
        return { type: "unary", op, arg: parseUnary() };
      }
      return parsePostfix();
    }

    function parsePostfix() {
      let node = parsePrimary();
      while (peek() && peek().type === "op" && peek().value === "%") {
        next();
        node = { type: "percent", arg: node };
      }
      return node;
    }

    function parsePrimary() {
      const tok = peek();
      if (!tok) throw new CalcError("#ERROR!");

      if (tok.type === "num") {
        next();
        return { type: "lit", value: tok.value };
      }
      if (tok.type === "str") {
        next();
        return { type: "lit", value: tok.value };
      }
      if (tok.type === "lparen") {
        next();
        const inner = parseCompare();
        if (peek()) {
          if (peek().type !== "rparen") throw new CalcError("#ERROR!");
          next();
        }
        return inner;
      }

      let sheetName = null;
      if (tok.type === "sheet") {
        sheetName = next().value;
      }

      const idTok = next();
      if (!idTok || idTok.type !== "ident") throw new CalcError("#REF!");
      const upper = idTok.value.toUpperCase();

      if (!sheetName && peek() && peek().type === "lparen") {
        next(); // consume '('
        const args = [];
        if (peek() && peek().type !== "rparen") {
          while (true) {
            args.push(parseCompare());
            if (peek() && peek().type === "comma") {
              next();
            } else {
              break;
            }
          }
        }
        if (peek()) {
          if (peek().type !== "rparen") throw new CalcError("#ERROR!");
          next();
        }
        return { type: "call", name: upper, args };
      }

      if (upper === "TRUE" || upper === "VERDADERO") return { type: "lit", value: true };
      if (upper === "FALSE" || upper === "FALSO") return { type: "lit", value: false };

      if (peek() && peek().type === "colon") {
        next();
        const endTok = next();
        if (!endTok || endTok.type !== "ident") throw new CalcError("#REF!");
        return { type: "range", sheet: sheetName, start: idTok.value, end: endTok.value };
      }

      if (parseCellRef(idTok.value)) {
        return { type: "ref", sheet: sheetName, ref: idTok.value.replace(/\$/g, "").toUpperCase() };
      }

      throw new CalcError("#NAME?");
    }

    const ast = parseCompare();
    if (pos < tokens.length) throw new CalcError("#ERROR!");
    return ast;
  }

  // ======================== FUNCTION REGISTRY ========================

  function flattenNumeric(args, evalArg) {
    const nums = [];
    for (const a of args) {
      const val = evalArg(a);
      if (Array.isArray(val)) {
        for (const row of val) {
          for (const item of (Array.isArray(row) ? row : [row])) {
            if (isErr(item)) throw new CalcError(item);
            if (typeof item === "number") nums.push(item);
            else if (typeof item === "boolean") nums.push(item ? 1 : 0);
            else if (item !== "" && item !== null && !Number.isNaN(Number(item))) nums.push(Number(item));
          }
        }
      } else {
        if (isErr(val)) throw new CalcError(val);
        if (typeof val === "number") nums.push(val);
        else if (typeof val === "boolean") nums.push(val ? 1 : 0);
        else if (val !== "" && val !== null && !Number.isNaN(Number(val))) nums.push(Number(val));
      }
    }
    return nums;
  }

  function flattenAll(args, evalArg) {
    const out = [];
    for (const a of args) {
      const val = evalArg(a);
      if (Array.isArray(val)) {
        for (const row of val) {
          for (const item of (Array.isArray(row) ? row : [row])) out.push(item);
        }
      } else {
        out.push(val);
      }
    }
    return out;
  }

  function asMatrix(val) {
    if (!Array.isArray(val)) return [[val]];
    return Array.isArray(val[0]) ? val : [val];
  }

  const FUNCTIONS = {
    // Math
    SUM: (args, ev) => flattenNumeric(args, ev).reduce((a, b) => a + b, 0),
    PRODUCT: (args, ev) => flattenNumeric(args, ev).reduce((a, b) => a * b, 1),
    AVERAGE: (args, ev) => {
      const nums = flattenNumeric(args, ev);
      if (!nums.length) throw new CalcError("#DIV/0!");
      return nums.reduce((a, b) => a + b, 0) / nums.length;
    },
    MIN: (args, ev) => {
      const nums = flattenNumeric(args, ev);
      return nums.length ? Math.min(...nums) : 0;
    },
    MAX: (args, ev) => {
      const nums = flattenNumeric(args, ev);
      return nums.length ? Math.max(...nums) : 0;
    },
    MEDIAN: (args, ev) => {
      const nums = flattenNumeric(args, ev).sort((a, b) => a - b);
      if (!nums.length) throw new CalcError("#NUM!");
      const mid = Math.floor(nums.length / 2);
      return nums.length % 2 ? nums[mid] : (nums[mid - 1] + nums[mid]) / 2;
    },
    MODE: (args, ev) => {
      const nums = flattenNumeric(args, ev);
      if (!nums.length) throw new CalcError("#N/A");
      const counts = new Map();
      let best = nums[0], bestC = 0;
      for (const n of nums) {
        const c = (counts.get(n) || 0) + 1;
        counts.set(n, c);
        if (c > bestC) { bestC = c; best = n; }
      }
      if (bestC <= 1) throw new CalcError("#N/A");
      return best;
    },
    STDEV: (args, ev) => {
      const nums = flattenNumeric(args, ev);
      if (nums.length < 2) throw new CalcError("#DIV/0!");
      const avg = nums.reduce((a, b) => a + b, 0) / nums.length;
      return Math.sqrt(nums.reduce((s, x) => s + (x - avg) ** 2, 0) / (nums.length - 1));
    },
    VAR: (args, ev) => {
      const nums = flattenNumeric(args, ev);
      if (nums.length < 2) throw new CalcError("#DIV/0!");
      const avg = nums.reduce((a, b) => a + b, 0) / nums.length;
      return nums.reduce((s, x) => s + (x - avg) ** 2, 0) / (nums.length - 1);
    },
    COUNT: (args, ev) => flattenAll(args, ev).filter((v) => typeof v === "number" || (v !== "" && typeof v !== "boolean" && !Number.isNaN(Number(v)))).length,
    COUNTA: (args, ev) => flattenAll(args, ev).filter((v) => v !== "" && v !== null && v !== undefined).length,
    COUNTBLANK: (args, ev) => flattenAll(args, ev).filter((v) => v === "" || v === null || v === undefined).length,
    COUNTIF: (args, ev) => {
      if (args.length < 2) throw new CalcError("#VALUE!");
      const items = flattenAll([args[0]], ev);
      const crit = ev(args[1]);
      return items.filter((v) => matchCriteria(v, crit)).length;
    },
    COUNTIFS: (args, ev) => {
      if (args.length < 2 || args.length % 2 !== 0) throw new CalcError("#VALUE!");
      const pairs = [];
      for (let i = 0; i < args.length; i += 2) {
        pairs.push([flattenAll([args[i]], ev), ev(args[i + 1])]);
      }
      const len = pairs[0][0].length;
      let count = 0;
      for (let r = 0; r < len; r++) {
        if (pairs.every(([arr, crit]) => matchCriteria(arr[r], crit))) count++;
      }
      return count;
    },
    SUMIF: (args, ev) => {
      if (args.length < 2) throw new CalcError("#VALUE!");
      const range = flattenAll([args[0]], ev);
      const crit = ev(args[1]);
      const sumRange = args[2] ? flattenAll([args[2]], ev) : range;
      let total = 0;
      for (let i = 0; i < range.length; i++) {
        if (matchCriteria(range[i], crit) && !Number.isNaN(Number(sumRange[i]))) {
          total += Number(sumRange[i] || 0);
        }
      }
      return total;
    },
    SUMIFS: (args, ev) => {
      if (args.length < 3 || (args.length - 1) % 2 !== 0) throw new CalcError("#VALUE!");
      const sumRange = flattenAll([args[0]], ev);
      const pairs = [];
      for (let i = 1; i < args.length; i += 2) {
        pairs.push([flattenAll([args[i]], ev), ev(args[i + 1])]);
      }
      let total = 0;
      for (let r = 0; r < sumRange.length; r++) {
        if (pairs.every(([arr, crit]) => matchCriteria(arr[r], crit))) {
          const n = Number(sumRange[r] || 0);
          if (!Number.isNaN(n)) total += n;
        }
      }
      return total;
    },
    AVERAGEIF: (args, ev) => {
      if (args.length < 2) throw new CalcError("#VALUE!");
      const range = flattenAll([args[0]], ev);
      const crit = ev(args[1]);
      const avgRange = args[2] ? flattenAll([args[2]], ev) : range;
      let sum = 0, cnt = 0;
      for (let i = 0; i < range.length; i++) {
        if (matchCriteria(range[i], crit) && avgRange[i] !== "" && !Number.isNaN(Number(avgRange[i]))) {
          sum += Number(avgRange[i]);
          cnt++;
        }
      }
      if (!cnt) throw new CalcError("#DIV/0!");
      return sum / cnt;
    },
    AVERAGEIFS: (args, ev) => {
      if (args.length < 3 || (args.length - 1) % 2 !== 0) throw new CalcError("#VALUE!");
      const avgRange = flattenAll([args[0]], ev);
      const pairs = [];
      for (let i = 1; i < args.length; i += 2) pairs.push([flattenAll([args[i]], ev), ev(args[i + 1])]);
      let sum = 0, cnt = 0;
      for (let r = 0; r < avgRange.length; r++) {
        if (pairs.every(([arr, crit]) => matchCriteria(arr[r], crit)) && avgRange[r] !== "" && !Number.isNaN(Number(avgRange[r]))) {
          sum += Number(avgRange[r]);
          cnt++;
        }
      }
      if (!cnt) throw new CalcError("#DIV/0!");
      return sum / cnt;
    },
    SUMPRODUCT: (args, ev) => {
      const arrays = args.map((a) => flattenAll([a], ev).map((x) => (typeof x === "number" ? x : Number(x) || 0)));
      const len = arrays[0].length;
      let total = 0;
      for (let i = 0; i < len; i++) {
        let p = 1;
        for (const arr of arrays) p *= (arr[i] ?? 0);
        total += p;
      }
      return total;
    },
    LARGE: (args, ev) => {
      const nums = flattenNumeric([args[0]], ev).sort((a, b) => b - a);
      const k = Math.floor(toNum(ev(args[1])));
      if (k < 1 || k > nums.length) throw new CalcError("#NUM!");
      return nums[k - 1];
    },
    SMALL: (args, ev) => {
      const nums = flattenNumeric([args[0]], ev).sort((a, b) => a - b);
      const k = Math.floor(toNum(ev(args[1])));
      if (k < 1 || k > nums.length) throw new CalcError("#NUM!");
      return nums[k - 1];
    },
    PERCENTILE: (args, ev) => {
      const nums = flattenNumeric([args[0]], ev).sort((a, b) => a - b);
      const p = toNum(ev(args[1]));
      if (!nums.length || p < 0 || p > 1) throw new CalcError("#NUM!");
      const idx = (nums.length - 1) * p;
      const lo = Math.floor(idx), hi = Math.ceil(idx);
      return nums[lo] + (nums[hi] - nums[lo]) * (idx - lo);
    },
    RANK: (args, ev) => {
      const val = toNum(ev(args[0]));
      const nums = flattenNumeric([args[1]], ev);
      const order = args[2] ? toNum(ev(args[2])) : 0;
      const sorted = [...nums].sort((a, b) => (order ? a - b : b - a));
      const pos = sorted.indexOf(val);
      if (pos === -1) throw new CalcError("#N/A");
      return pos + 1;
    },
    ABS: (args, ev) => Math.abs(toNum(ev(args[0]))),
    ROUND: (args, ev) => {
      const n = toNum(ev(args[0]));
      const d = args[1] !== undefined ? Math.trunc(toNum(ev(args[1]))) : 0;
      const f = 10 ** d;
      return Math.round(n * f) / f;
    },
    ROUNDUP: (args, ev) => {
      const n = toNum(ev(args[0]));
      const d = args[1] !== undefined ? Math.trunc(toNum(ev(args[1]))) : 0;
      const f = 10 ** d;
      return (n >= 0 ? Math.ceil(n * f) : Math.floor(n * f)) / f;
    },
    ROUNDDOWN: (args, ev) => {
      const n = toNum(ev(args[0]));
      const d = args[1] !== undefined ? Math.trunc(toNum(ev(args[1]))) : 0;
      const f = 10 ** d;
      return Math.trunc(n * f) / f;
    },
    INT: (args, ev) => Math.floor(toNum(ev(args[0]))),
    MOD: (args, ev) => {
      const a = toNum(ev(args[0])), b = toNum(ev(args[1]));
      if (b === 0) throw new CalcError("#DIV/0!");
      return ((a % b) + b) % b;
    },
    POWER: (args, ev) => toNum(ev(args[0])) ** toNum(ev(args[1])),
    SQRT: (args, ev) => {
      const n = toNum(ev(args[0]));
      if (n < 0) throw new CalcError("#NUM!");
      return Math.sqrt(n);
    },
    RAND: () => Math.random(),
    RANDBETWEEN: (args, ev) => {
      const a = Math.ceil(toNum(ev(args[0]))), b = Math.floor(toNum(ev(args[1])));
      if (a > b) throw new CalcError("#NUM!");
      return Math.floor(Math.random() * (b - a + 1)) + a;
    },
    PI: () => Math.PI,
    SIN: (args, ev) => Math.sin(toNum(ev(args[0]))),
    COS: (args, ev) => Math.cos(toNum(ev(args[0]))),
    TAN: (args, ev) => Math.tan(toNum(ev(args[0]))),
    LOG: (args, ev) => {
      const n = toNum(ev(args[0])), base = args[1] !== undefined ? toNum(ev(args[1])) : 10;
      if (n <= 0 || base <= 0 || base === 1) throw new CalcError("#NUM!");
      return Math.log(n) / Math.log(base);
    },
    LOG10: (args, ev) => {
      const n = toNum(ev(args[0]));
      if (n <= 0) throw new CalcError("#NUM!");
      return Math.log10(n);
    },
    LN: (args, ev) => {
      const n = toNum(ev(args[0]));
      if (n <= 0) throw new CalcError("#NUM!");
      return Math.log(n);
    },
    EXP: (args, ev) => Math.exp(toNum(ev(args[0]))),
    SIGN: (args, ev) => Math.sign(toNum(ev(args[0]))),
    CEILING: (args, ev) => {
      const n = toNum(ev(args[0])), sig = toNum(ev(args[1] || 1));
      if (sig === 0) return 0;
      return Math.ceil(n / sig) * sig;
    },
    FLOOR: (args, ev) => {
      const n = toNum(ev(args[0])), sig = toNum(ev(args[1] || 1));
      if (sig === 0) throw new CalcError("#DIV/0!");
      return Math.floor(n / sig) * sig;
    },
    FACT: (args, ev) => {
      const n = Math.floor(toNum(ev(args[0])));
      if (n < 0) throw new CalcError("#NUM!");
      let r = 1;
      for (let i = 2; i <= n; i++) r *= i;
      return r;
    },

    // Logic
    IF: (args, ev) => {
      const cond = toBool(ev(args[0]));
      return cond ? (args[1] !== undefined ? ev(args[1]) : true) : (args[2] !== undefined ? ev(args[2]) : false);
    },
    IFS: (args, ev) => {
      for (let i = 0; i + 1 < args.length; i += 2) {
        if (toBool(ev(args[i]))) return ev(args[i + 1]);
      }
      throw new CalcError("#N/A");
    },
    IFERROR: (args, ev) => {
      try {
        const res = ev(args[0]);
        if (isErr(res)) return args[1] !== undefined ? ev(args[1]) : "";
        return res;
      } catch {
        return args[1] !== undefined ? ev(args[1]) : "";
      }
    },
    IFNA: (args, ev) => {
      try {
        const res = ev(args[0]);
        if (res === "#N/A") return args[1] !== undefined ? ev(args[1]) : "";
        return res;
      } catch (e) {
        if (e.code === "#N/A") return args[1] !== undefined ? ev(args[1]) : "";
        throw e;
      }
    },
    AND: (args, ev) => flattenAll(args, ev).every((v) => toBool(v)),
    OR: (args, ev) => flattenAll(args, ev).some((v) => toBool(v)),
    NOT: (args, ev) => !toBool(ev(args[0])),
    XOR: (args, ev) => flattenAll(args, ev).filter((v) => toBool(v)).length % 2 === 1,
    TRUE: () => true,
    FALSE: () => false,
    SWITCH: (args, ev) => {
      const expr = ev(args[0]);
      for (let i = 1; i + 1 < args.length; i += 2) {
        if (String(expr).toLowerCase() === String(ev(args[i])).toLowerCase()) return ev(args[i + 1]);
      }
      if (args.length % 2 === 0) return ev(args[args.length - 1]);
      throw new CalcError("#N/A");
    },

    // Lookup & Dynamic Arrays
    VLOOKUP: (args, ev) => {
      const key = ev(args[0]);
      const mat = asMatrix(ev(args[1]));
      const colIdx = Math.floor(toNum(ev(args[2]))) - 1;
      const exact = args[3] !== undefined ? !toBool(ev(args[3])) : false;
      if (colIdx < 0 || colIdx >= (mat[0]?.length || 0)) throw new CalcError("#REF!");
      for (const row of mat) {
        if (exact ? String(row[0]).toLowerCase() === String(key).toLowerCase() : String(row[0]).toLowerCase() === String(key).toLowerCase()) {
          return row[colIdx] ?? "";
        }
      }
      if (!exact) {
        let best = null;
        for (const row of mat) {
          if (Number(row[0]) <= Number(key)) best = row[colIdx];
        }
        if (best !== null) return best;
      }
      throw new CalcError("#N/A");
    },
    HLOOKUP: (args, ev) => {
      const key = ev(args[0]);
      const mat = asMatrix(ev(args[1]));
      const rowIdx = Math.floor(toNum(ev(args[2]))) - 1;
      if (rowIdx < 0 || rowIdx >= mat.length) throw new CalcError("#REF!");
      const c = (mat[0] || []).findIndex((v) => String(v).toLowerCase() === String(key).toLowerCase());
      if (c === -1) throw new CalcError("#N/A");
      return mat[rowIdx][c] ?? "";
    },
    XLOOKUP: (args, ev) => {
      const key = ev(args[0]);
      const lookup = flattenAll([args[1]], ev);
      const ret = flattenAll([args[2]], ev);
      const idx = lookup.findIndex((v) => String(v).toLowerCase() === String(key).toLowerCase());
      if (idx === -1) {
        if (args[3] !== undefined) return ev(args[3]);
        throw new CalcError("#N/A");
      }
      return ret[idx] ?? "";
    },
    INDEX: (args, ev) => {
      const mat = asMatrix(ev(args[0]));
      const r = Math.floor(toNum(ev(args[1]))) - 1;
      const c = args[2] !== undefined ? Math.floor(toNum(ev(args[2]))) - 1 : 0;
      if (r < 0 || r >= mat.length || c < 0 || c >= (mat[0]?.length || 0)) throw new CalcError("#REF!");
      return mat[r][c] ?? "";
    },
    MATCH: (args, ev) => {
      const key = ev(args[0]);
      const arr = flattenAll([args[1]], ev);
      const idx = arr.findIndex((v) => String(v).toLowerCase() === String(key).toLowerCase());
      if (idx === -1) throw new CalcError("#N/A");
      return idx + 1;
    },
    CHOOSE: (args, ev) => {
      const idx = Math.floor(toNum(ev(args[0])));
      if (idx < 1 || idx >= args.length) throw new CalcError("#VALUE!");
      return ev(args[idx]);
    },
    ROW: (args, ev, ctx) => {
      if (!args.length) return ctx.row + 1;
      if (args[0].type === "ref") return parseCellRef(args[0].ref).row + 1;
      return ctx.row + 1;
    },
    COLUMN: (args, ev, ctx) => {
      if (!args.length) return ctx.col + 1;
      if (args[0].type === "ref") return parseCellRef(args[0].ref).col + 1;
      return ctx.col + 1;
    },
    ROWS: (args, ev) => asMatrix(ev(args[0])).length,
    COLUMNS: (args, ev) => (asMatrix(ev(args[0]))[0] || []).length,
    UNIQUE: (args, ev) => {
      const seen = new Set();
      return flattenAll([args[0]], ev).filter((v) => {
        const k = String(v);
        if (v === "" || seen.has(k)) return false;
        seen.add(k);
        return true;
      }).join(", ");
    },
    SORT: (args, ev) => {
      const items = flattenAll([args[0]], ev).filter((v) => v !== "");
      const desc = args[2] ? toNum(ev(args[2])) < 0 : false;
      items.sort((a, b) => (typeof a === "number" && typeof b === "number" ? (desc ? b - a : a - b) : (desc ? String(b).localeCompare(String(a)) : String(a).localeCompare(String(b)))));
      return items.join(", ");
    },

    // Text
    CONCAT: (args, ev) => flattenAll(args, ev).map((v) => toStr(v)).join(""),
    TEXTJOIN: (args, ev) => {
      const delim = toStr(ev(args[0]));
      const ignoreEmpty = toBool(ev(args[1]));
      const items = flattenAll(args.slice(2), ev).map((v) => toStr(v));
      return (ignoreEmpty ? items.filter((s) => s !== "") : items).join(delim);
    },
    LEFT: (args, ev) => toStr(ev(args[0])).slice(0, Math.max(0, args[1] !== undefined ? Math.floor(toNum(ev(args[1]))) : 1)),
    RIGHT: (args, ev) => {
      const s = toStr(ev(args[0]));
      const n = Math.max(0, args[1] !== undefined ? Math.floor(toNum(ev(args[1]))) : 1);
      return n === 0 ? "" : s.slice(-n);
    },
    MID: (args, ev) => {
      const s = toStr(ev(args[0]));
      const start = Math.max(1, Math.floor(toNum(ev(args[1])))) - 1;
      const len = Math.max(0, Math.floor(toNum(ev(args[2]))));
      return s.slice(start, start + len);
    },
    LEN: (args, ev) => toStr(ev(args[0])).length,
    LOWER: (args, ev) => toStr(ev(args[0])).toLowerCase(),
    UPPER: (args, ev) => toStr(ev(args[0])).toUpperCase(),
    PROPER: (args, ev) => toStr(ev(args[0])).replace(/\w\S*/g, (w) => w[0].toUpperCase() + w.slice(1).toLowerCase()),
    TRIM: (args, ev) => toStr(ev(args[0])).trim().replace(/\s+/g, " "),
    SUBSTITUTE: (args, ev) => toStr(ev(args[0])).split(toStr(ev(args[1]))).join(toStr(ev(args[2]))),
    REPLACE: (args, ev) => {
      const s = toStr(ev(args[0]));
      const st = Math.max(1, Math.floor(toNum(ev(args[1])))) - 1;
      const n = Math.max(0, Math.floor(toNum(ev(args[2]))));
      return s.slice(0, st) + toStr(ev(args[3])) + s.slice(st + n);
    },
    FIND: (args, ev) => {
      const sub = toStr(ev(args[0])), str = toStr(ev(args[1]));
      const pos = str.indexOf(sub, args[2] ? Math.max(0, Math.floor(toNum(ev(args[2]))) - 1) : 0);
      if (pos === -1) throw new CalcError("#VALUE!");
      return pos + 1;
    },
    SEARCH: (args, ev) => {
      const sub = toStr(ev(args[0])).toLowerCase(), str = toStr(ev(args[1])).toLowerCase();
      const pos = str.indexOf(sub, args[2] ? Math.max(0, Math.floor(toNum(ev(args[2]))) - 1) : 0);
      if (pos === -1) throw new CalcError("#VALUE!");
      return pos + 1;
    },
    VALUE: (args, ev) => toNum(ev(args[0])),
    REPT: (args, ev) => toStr(ev(args[0])).repeat(Math.max(0, Math.floor(toNum(ev(args[1]))))),
    TEXT: (args, ev) => {
      const v = ev(args[0]);
      const fmt = toStr(ev(args[1]));
      if (typeof v === "number") {
        if (fmt.includes("%")) return `${(v * 100).toFixed(fmt.includes(".00") ? 2 : 0)}%`;
        if (fmt.includes("$")) return `$${v.toLocaleString("es-CO", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
        const dec = (fmt.split(".")[1] || "").length;
        return dec ? v.toFixed(dec) : String(Math.round(v));
      }
      return String(v);
    },

    // Dates
    TODAY: () => dateToSerial(new Date()),
    NOW: () => {
      const d = new Date();
      return dateToSerial(d) + (d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds()) / 86400;
    },
    DATE: (args, ev) => dateToSerial(new Date(Math.floor(toNum(ev(args[0]))), Math.floor(toNum(ev(args[1]))) - 1, Math.floor(toNum(ev(args[2]))))),
    YEAR: (args, ev) => serialToDate(toNum(ev(args[0]))).getFullYear(),
    MONTH: (args, ev) => serialToDate(toNum(args[0])).getMonth() + 1,
    DAY: (args, ev) => serialToDate(toNum(args[0])).getDate(),
    WEEKDAY: (args, ev) => serialToDate(toNum(args[0])).getDay() + 1,
    DATEDIF: (args, ev) => {
      const d1 = serialToDate(toNum(ev(args[0]))), d2 = serialToDate(toNum(ev(args[1])));
      const unit = toStr(ev(args[2])).toUpperCase();
      if (unit === "D") return Math.round((d2 - d1) / MS_PER_DAY);
      if (unit === "M") return (d2.getFullYear() - d1.getFullYear()) * 12 + (d2.getMonth() - d1.getMonth());
      if (unit === "Y") return d2.getFullYear() - d1.getFullYear();
      throw new CalcError("#NUM!");
    },
    EDATE: (args, ev) => {
      const d = serialToDate(toNum(ev(args[0])));
      d.setMonth(d.getMonth() + Math.floor(toNum(ev(args[1]))));
      return dateToSerial(d);
    },
    EOMONTH: (args, ev) => {
      const d = serialToDate(toNum(ev(args[0])));
      const res = new Date(d.getFullYear(), d.getMonth() + Math.floor(toNum(ev(args[1]))) + 1, 0);
      return dateToSerial(res);
    },
    HOUR: (args, ev) => Math.floor((toNum(ev(args[0])) % 1) * 24),
    MINUTE: (args, ev) => Math.floor(((toNum(ev(args[0])) % 1) * 1440) % 60),
    SECOND: (args, ev) => Math.round(((toNum(ev(args[0])) % 1) * 86400) % 60),

    // Financial
    PMT: (args, ev) => {
      const r = toNum(ev(args[0])), n = toNum(ev(args[1])), pv = toNum(ev(args[2]));
      const fv = args[3] ? toNum(ev(args[3])) : 0;
      if (r === 0) return -(pv + fv) / n;
      const pvif = (1 + r) ** n;
      return -(r * (pv * pvif + fv)) / (pvif - 1);
    },
    FV: (args, ev) => {
      const r = toNum(ev(args[0])), n = toNum(ev(args[1])), pmt = toNum(ev(args[2])), pv = args[3] ? toNum(ev(args[3])) : 0;
      if (r === 0) return -(pv + pmt * n);
      return -(pv * ((1 + r) ** n) + pmt * (((1 + r) ** n - 1) / r));
    },
    PV: (args, ev) => {
      const r = toNum(ev(args[0])), n = toNum(ev(args[1])), pmt = toNum(ev(args[2])), fv = args[3] ? toNum(ev(args[3])) : 0;
      if (r === 0) return -(fv + pmt * n);
      return -(fv + pmt * (((1 + r) ** n - 1) / r)) / ((1 + r) ** n);
    },
    NPER: (args, ev) => {
      const r = toNum(ev(args[0])), pmt = toNum(ev(args[1])), pv = toNum(ev(args[2]));
      if (r === 0) return -pv / pmt;
      return Math.log(pmt / (pmt + pv * r)) / Math.log(1 + r);
    },
    NPV: (args, ev) => {
      const r = toNum(ev(args[0]));
      const flows = flattenNumeric(args.slice(1), ev);
      return flows.reduce((acc, cf, i) => acc + cf / ((1 + r) ** (i + 1)), 0);
    },
    IRR: (args, ev) => {
      const flows = flattenNumeric([args[0]], ev);
      let guess = args[1] !== undefined ? toNum(ev(args[1])) : 0.1;
      for (let it = 0; it < 60; it++) {
        let npv = 0, dnpv = 0;
        for (let t = 0; t < flows.length; t++) {
          npv += flows[t] / ((1 + guess) ** t);
          dnpv -= t * flows[t] / ((1 + guess) ** (t + 1));
        }
        if (Math.abs(npv) < 1e-7) return guess;
        if (dnpv === 0) break;
        guess -= npv / dnpv;
      }
      throw new CalcError("#NUM!");
    },

    // Info & Super-Excel Extras
    ISBLANK: (args, ev) => ev(args[0]) === "",
    ISNUMBER: (args, ev) => typeof ev(args[0]) === "number",
    ISTEXT: (args, ev) => typeof ev(args[0]) === "string" && !isErr(ev(args[0])),
    ISERROR: (args, ev) => { try { return isErr(ev(args[0])); } catch { return true; } },
    ISNA: (args, ev) => { try { return ev(args[0]) === "#N/A"; } catch (e) { return e.code === "#N/A"; } },
    TYPE: (args, ev) => {
      const v = ev(args[0]);
      if (typeof v === "number") return 1;
      if (typeof v === "string") return isErr(v) ? 16 : 2;
      if (typeof v === "boolean") return 4;
      return 1;
    },
    REGEXMATCH: (args, ev) => new RegExp(toStr(ev(args[1]))).test(toStr(ev(args[0]))),
    REGEXEXTRACT: (args, ev) => {
      const m = new RegExp(toStr(ev(args[1]))).exec(toStr(ev(args[0])));
      if (!m) throw new CalcError("#N/A");
      return m[1] ?? m[0];
    },
    JSONGET: (args, ev) => {
      try {
        const obj = JSON.parse(toStr(ev(args[0])));
        const path = toStr(ev(args[1])).split(".");
        let cur = obj;
        for (const p of path) cur = cur?.[p];
        return cur ?? "";
      } catch {
        throw new CalcError("#VALUE!");
      }
    },
    SPARKLINE: (args, ev) => {
      const nums = flattenNumeric([args[0]], ev);
      if (!nums.length) return "";
      const blocks = "▁▂▃▄▅▆▇█";
      const min = Math.min(...nums), max = Math.max(...nums);
      const span = max - min || 1;
      return nums.map((n) => blocks[Math.min(7, Math.floor(((n - min) / span) * 7.99))]).join("");
    },
    SLOPE: (args, ev) => {
      const y = flattenNumeric([args[0]], ev), x = flattenNumeric([args[1]], ev);
      if (x.length !== y.length || x.length < 2) throw new CalcError("#N/A");
      const mx = x.reduce((a, b) => a + b, 0) / x.length;
      const my = y.reduce((a, b) => a + b, 0) / y.length;
      let num = 0, den = 0;
      for (let i = 0; i < x.length; i++) {
        num += (x[i] - mx) * (y[i] - my);
        den += (x[i] - mx) ** 2;
      }
      if (den === 0) throw new CalcError("#DIV/0!");
      return num / den;
    },
    CORREL: (args, ev) => {
      const y = flattenNumeric([args[0]], ev), x = flattenNumeric([args[1]], ev);
      if (x.length !== y.length || x.length < 2) throw new CalcError("#N/A");
      const mx = x.reduce((a, b) => a + b, 0) / x.length;
      const my = y.reduce((a, b) => a + b, 0) / y.length;
      let num = 0, dx = 0, dy = 0;
      for (let i = 0; i < x.length; i++) {
        num += (x[i] - mx) * (y[i] - my);
        dx += (x[i] - mx) ** 2;
        dy += (y[i] - my) ** 2;
      }
      if (!dx || !dy) throw new CalcError("#DIV/0!");
      return num / Math.sqrt(dx * dy);
    },
    MROUND: (args, ev) => {
      const n = toNum(ev(args[0])), mult = toNum(ev(args[1]));
      if (mult === 0) return 0;
      return Math.round(n / mult) * mult;
    },
    DAYS: (args, ev) => {
      const parseD = (v) => {
        if (typeof v === "number") return v;
        const s = String(v ?? "").trim();
        if (s !== "" && !Number.isNaN(Number(s))) return Number(s);
        const dt = Date.parse(s);
        if (!Number.isNaN(dt)) return (dt - EXCEL_EPOCH) / MS_PER_DAY;
        throw new CalcError("#VALUE!");
      };
      return Math.round(parseD(ev(args[0])) - parseD(ev(args[1])));
    },
    ISEVEN: (args, ev) => Math.trunc(toNum(ev(args[0]))) % 2 === 0,
    ISODD: (args, ev) => Math.abs(Math.trunc(toNum(ev(args[0])))) % 2 === 1,
    TEXTBEFORE: (args, ev) => {
      const s = toStr(ev(args[0])), d = toStr(ev(args[1]));
      const idx = s.indexOf(d);
      if (idx === -1) throw new CalcError("#N/A");
      return s.slice(0, idx);
    },
    TEXTAFTER: (args, ev) => {
      const s = toStr(ev(args[0])), d = toStr(ev(args[1]));
      const idx = s.indexOf(d);
      if (idx === -1) throw new CalcError("#N/A");
      return s.slice(idx + d.length);
    },
    SUBTOTAL: (args, ev) => {
      const fnCode = Math.floor(toNum(ev(args[0]))) % 100;
      const rest = args.slice(1);
      if (fnCode === 1) return FUNCTIONS.AVERAGE(rest, ev);
      if (fnCode === 2) return FUNCTIONS.COUNT(rest, ev);
      if (fnCode === 3) return FUNCTIONS.COUNTA(rest, ev);
      if (fnCode === 4) return FUNCTIONS.MAX(rest, ev);
      if (fnCode === 5) return FUNCTIONS.MIN(rest, ev);
      if (fnCode === 6) return FUNCTIONS.PRODUCT(rest, ev);
      if (fnCode === 9) return FUNCTIONS.SUM(rest, ev);
      throw new CalcError("#VALUE!");
    },
    REGEXREPLACE: (args, ev) => toStr(ev(args[0])).replace(new RegExp(toStr(ev(args[1])), "g"), toStr(ev(args[2] ?? ""))),
    SLUGIFY: (args, ev) => toStr(ev(args[0])).normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, ""),
    WORDCOUNT: (args, ev) => {
      const s = toStr(ev(args[0])).trim();
      return s ? s.split(/\s+/).length : 0;
    },
    SENTIMENT: (args, ev) => {
      const s = toStr(ev(args[0])).toLowerCase();
      const pos = ["bueno", "excelente", "genial", "cumplida", "logrado", "ganancia", "positivo", "great", "good", "profit", "win", "ok"];
      const neg = ["malo", "error", "fallo", "excedido", "perdida", "pérdida", "negativo", "critico", "crítico", "bad", "fail", "loss"];
      let score = 0;
      pos.forEach((w) => { if (s.includes(w)) score++; });
      neg.forEach((w) => { if (s.includes(w)) score--; });
      return score > 0 ? "Positivo" : score < 0 ? "Negativo" : "Neutral";
    },
    HASH: (args, ev) => {
      const s = toStr(ev(args[0]));
      let h = 2166136261;
      for (let i = 0; i < s.length; i++) {
        h ^= s.charCodeAt(i);
        h = Math.imul(h, 16777619);
      }
      return (h >>> 0).toString(16).padStart(8, "0");
    },
    BASE64: (args, ev) => btoa(unescape(encodeURIComponent(toStr(ev(args[0]))))),
    UNBASE64: (args, ev) => {
      try { return decodeURIComponent(escape(atob(toStr(ev(args[0]))))); }
      catch { throw new CalcError("#VALUE!"); }
    },
    CAGR: (args, ev) => {
      const start = toNum(ev(args[0])), end = toNum(ev(args[1])), periods = toNum(ev(args[2]));
      if (start <= 0 || periods <= 0) throw new CalcError("#DIV/0!");
      return (end / start) ** (1 / periods) - 1;
    },
    MARGIN: (args, ev) => {
      const rev = toNum(ev(args[0])), cost = toNum(ev(args[1]));
      if (rev === 0) throw new CalcError("#DIV/0!");
      return (rev - cost) / rev;
    },
    MARKUP: (args, ev) => {
      const cost = toNum(ev(args[0])), m = toNum(ev(args[1]));
      if (m >= 1) throw new CalcError("#DIV/0!");
      return cost / (1 - m);
    },
    RANGEJOIN: (args, ev) => {
      const sep = args.length > 1 ? toStr(ev(args[1])) : ", ";
      const v = ev(args[0]);
      const arr = Array.isArray(v) ? v.flat() : [v];
      return arr.filter((x) => x !== "" && x != null).map(toStr).join(sep);
    },
    ZSCORE: (args, ev) => {
      const x = toNum(ev(args[0]));
      const nums = flattenNumeric([args[1]], ev);
      if (nums.length < 2) throw new CalcError("#DIV/0!");
      const mean = nums.reduce((a, b) => a + b, 0) / nums.length;
      const sd = Math.sqrt(nums.reduce((a, b) => a + (b - mean) ** 2, 0) / (nums.length - 1));
      if (!sd) throw new CalcError("#DIV/0!");
      return (x - mean) / sd;
    },
  };

  // Spanish aliases mapped cleanly to canonical functions
  const ES_ALIASES = {
    SUMA: "SUM", "SUMAR.SI": "SUMIF", "SUMAR.SI.CONJUNTO": "SUMIFS", SUMAPRODUCTO: "SUMPRODUCT",
    PRODUCTO: "PRODUCT", PROMEDIO: "AVERAGE", "PROMEDIO.SI": "AVERAGEIF", "PROMEDIO.SI.CONJUNTO": "AVERAGEIFS",
    MEDIANA: "MEDIAN", MODA: "MODE", DESVEST: "STDEV", CONTAR: "COUNT", CONTARA: "COUNTA",
    "CONTAR.BLANCO": "COUNTBLANK", "CONTAR.SI": "COUNTIF", "CONTAR.SI.CONJUNTO": "COUNTIFS",
    "K.ESIMO.MAYOR": "LARGE", "K.ESIMO.MENOR": "SMALL", PERCENTIL: "PERCENTILE", JERARQUIA: "RANK",
    REDONDEAR: "ROUND", "REDONDEAR.MAS": "ROUNDUP", "REDONDEAR.MENOS": "ROUNDDOWN", ENTERO: "INT",
    "REDOND.MULT": "MROUND", DIAS: "DAYS", "ES.PAR": "ISEVEN", "ES.IMPAR": "ISODD",
    TEXTOANTES: "TEXTBEFORE", TEXTODESPUES: "TEXTAFTER", SUBTOTALES: "SUBTOTAL",
    RESIDUO: "MOD", POTENCIA: "POWER", RAIZ: "SQRT", ALEATORIO: "RAND", "ALEATORIO.ENTRE": "RANDBETWEEN",
    SENO: "SIN", SIGNO: "SIGN", "MULTIPLO.SUPERIOR": "CEILING", "MULTIPLO.INFERIOR": "FLOOR",
    SI: "IF", "SI.CONJUNTO": "IFS", "SI.ERROR": "IFERROR", "SI.ND": "IFNA",
    Y: "AND", O: "OR", NO: "NOT", VERDADERO: "TRUE", FALSO: "FALSE", CAMBIAR: "SWITCH",
    BUSCARV: "VLOOKUP", BUSCARH: "HLOOKUP", BUSCARX: "XLOOKUP", INDICE: "INDEX", COINCIDIR: "MATCH",
    ELEGIR: "CHOOSE", FILA: "ROW", COLUMNA: "COLUMN", FILAS: "ROWS", COLUMNAS: "COLUMNS",
    UNICOS: "UNIQUE", ORDENAR: "SORT",
    CONCATENAR: "CONCAT", UNIRCADENAS: "TEXTJOIN", IZQUIERDA: "LEFT", DERECHA: "RIGHT",
    EXTRAE: "MID", LARGO: "LEN", MINUSC: "LOWER", MAYUSC: "UPPER", NOMPROPIO: "PROPER",
    ESPACIOS: "TRIM", SUSTITUIR: "SUBSTITUTE", REEMPLAZAR: "REPLACE", ENCONTRAR: "FIND",
    HALLAR: "SEARCH", VALOR: "VALUE", REPETIR: "REPT", TEXTO: "TEXT",
    HOY: "TODAY", AHORA: "NOW", FECHA: "DATE", "AÑO": "YEAR", MES: "MONTH", DIA: "DAY",
    DIASEM: "WEEKDAY", SIFECHA: "DATEDIF", "FECHA.MES": "EDATE", "FIN.MES": "EOMONTH",
    HORA: "HOUR", MINUTO: "MINUTE", SEGUNDO: "SECOND",
    PAGO: "PMT", VF: "FV", VA: "PV", VNA: "NPV", TIR: "IRR",
    ESBLANCO: "ISBLANK", ESNUMERO: "ISNUMBER", ESTEXTO: "ISTEXT", ESERROR: "ISERROR",
    ESNOD: "ISNA", TIPO: "TYPE", PENDIENTE: "SLOPE", "COEF.DE.CORREL": "CORREL",
    "CONTAR.PALABRAS": "WORDCOUNT", SENTIMIENTO: "SENTIMENT", TCAC: "CAGR", MARGEN: "MARGIN",
  };

  for (const [es, en] of Object.entries(ES_ALIASES)) {
    FUNCTIONS[es] = FUNCTIONS[en];
  }

  const AUTOCOMPLETE_LIST = [
    { name: "SUMA", sig: "SUMA(num1; [num2]; ...)", desc: "Suma todos los números de un rango" },
    { name: "PROMEDIO", sig: "PROMEDIO(num1; [num2]; ...)", desc: "Calcula la media aritmética" },
    { name: "SI", sig: "SI(prueba_logica; valor_si; valor_no)", desc: "Evalúa una condición lógica" },
    { name: "SI.ERROR", sig: "SI.ERROR(valor; valor_si_error)", desc: "Devuelve un valor alternativo si hay error" },
    { name: "BUSCARV", sig: "BUSCARV(valor; matriz; col; [aprox])", desc: "Búsqueda vertical en tabla" },
    { name: "BUSCARX", sig: "BUSCARX(valor; buscar_en; devolver; [no_encontrado])", desc: "Búsqueda moderna bidireccional" },
    { name: "INDICE", sig: "INDICE(matriz; fila; [col])", desc: "Devuelve el valor en una posición" },
    { name: "COINCIDIR", sig: "COINCIDIR(valor; rango)", desc: "Posición relativa de un elemento" },
    { name: "CONTAR.SI", sig: "CONTAR.SI(rango; criterio)", desc: "Cuenta celdas que cumplen criterio" },
    { name: "SUMAR.SI", sig: "SUMAR.SI(rango; criterio; [rango_suma])", desc: "Suma celdas que cumplen criterio" },
    { name: "SUMAR.SI.CONJUNTO", sig: "SUMAR.SI.CONJUNTO(rango_suma; r1; c1; ...)", desc: "Suma con múltiples condiciones" },
    { name: "CONTAR", sig: "CONTAR(rango)", desc: "Cuenta celdas numéricas" },
    { name: "CONTARA", sig: "CONTARA(rango)", desc: "Cuenta celdas no vacías" },
    { name: "MAX", sig: "MAX(rango)", desc: "Valor máximo de un rango" },
    { name: "MIN", sig: "MIN(rango)", desc: "Valor mínimo de un rango" },
    { name: "MEDIANA", sig: "MEDIANA(rango)", desc: "Mediana estadística" },
    { name: "DESVEST", sig: "DESVEST(rango)", desc: "Desviación estándar muestral" },
    { name: "REDONDEAR", sig: "REDONDEAR(num; decimales)", desc: "Redondea a N decimales" },
    { name: "CONCATENAR", sig: "CONCATENAR(t1; t2; ...)", desc: "Une varios textos" },
    { name: "UNIRCADENAS", sig: "UNIRCADENAS(delim; ignorar_vacios; t1; ...)", desc: "Une textos con separador" },
    { name: "HOY", sig: "HOY()", desc: "Fecha actual" },
    { name: "AHORA", sig: "AHORA()", desc: "Fecha y hora actual" },
    { name: "PAGO", sig: "PAGO(tasa; nper; va)", desc: "Cuota periódica de préstamo" },
    { name: "TIR", sig: "TIR(flujos)", desc: "Tasa interna de retorno" },
    { name: "VNA", sig: "VNA(tasa; flujo1; ...)", desc: "Valor neto actual" },
    { name: "UNICOS", sig: "UNICOS(rango)", desc: "Lista valores únicos" },
    { name: "ORDENAR", sig: "ORDENAR(rango)", desc: "Ordena valores de un rango" },
    { name: "SPARKLINE", sig: "SPARKLINE(rango)", desc: "Mini gráfico de barras en la celda" },
    { name: "REGEXMATCH", sig: "REGEXMATCH(texto; patron)", desc: "Valida expresión regular" },
    { name: "REGEXREPLACE", sig: "REGEXREPLACE(texto; patron; reemplazo)", desc: "Reemplaza con expresión regular" },
    { name: "JSONGET", sig: "JSONGET(json; ruta)", desc: "Extrae campo de JSON" },
    { name: "SLUGIFY", sig: "SLUGIFY(texto)", desc: "Convierte texto a slug URL limpio" },
    { name: "WORDCOUNT", sig: "WORDCOUNT(texto)", desc: "Cuenta palabras en el texto" },
    { name: "SENTIMENT", sig: "SENTIMENT(texto)", desc: "Clasifica sentimiento (Positivo/Neutral/Negativo)" },
    { name: "HASH", sig: "HASH(texto)", desc: "Genera huella hash hexadecimal única" },
    { name: "BASE64", sig: "BASE64(texto)", desc: "Codifica texto en Base64" },
    { name: "CAGR", sig: "CAGR(inicio; fin; periodos)", desc: "Tasa de crecimiento anual compuesta" },
    { name: "MARGEN", sig: "MARGEN(ingreso; costo)", desc: "Calcula margen bruto porcentual" },
    { name: "ZSCORE", sig: "ZSCORE(valor; rango)", desc: "Puntuación Z estadística" },
  ];

  // ======================== WORKBOOK EVALUATOR ========================

  function recalculateWorkbook(sheets) {
    const sheetByName = new Map();
    sheets.forEach((s) => sheetByName.set(String(s.name).toLowerCase(), s));

    const cache = new Map(); // `${sheetIdx}:${ref}` -> evaluated value
    const visiting = new Set();

    function evalLiteral(raw) {
      if (raw === "" || raw === null || raw === undefined) return "";
      const s = String(raw);
      const u = s.trim().toUpperCase();
      if (u === "TRUE" || u === "VERDADERO") return true;
      if (u === "FALSE" || u === "FALSO") return false;
      if (!Number.isNaN(Number(s)) && s.trim() !== "") return Number(s);
      return s;
    }

    function getSheetIndex(name, fallbackIdx) {
      if (!name) return fallbackIdx;
      const idx = sheets.findIndex((s) => s.name.toLowerCase() === name.toLowerCase());
      if (idx === -1) throw new CalcError("#REF!");
      return idx;
    }

    function evalCell(sheetIdx, ref) {
      const key = `${sheetIdx}:${ref}`;
      if (cache.has(key)) return cache.get(key);
      if (visiting.has(key)) return "#CIRC!";

      const sheet = sheets[sheetIdx];
      if (!sheet) return "#REF!";
      const cellObj = (sheet.cells || {})[ref];
      if (!cellObj || cellObj.raw === undefined || cellObj.raw === "") {
        cache.set(key, "");
        return "";
      }

      const raw = String(cellObj.raw);
      if (!raw.startsWith("=")) {
        const val = evalLiteral(raw);
        cellObj.val = val;
        cache.set(key, val);
        return val;
      }

      visiting.add(key);
      let result;
      try {
        const ast = parseFormula(raw.slice(1));
        const rc = parseCellRef(ref) || { col: 0, row: 0 };
        result = evalAst(ast, sheetIdx, rc);
      } catch (e) {
        result = e instanceof CalcError ? e.code : "#ERROR!";
      } finally {
        visiting.delete(key);
      }

      cellObj.val = result;
      cache.set(key, result);
      return result;
    }

    function evalAst(node, sheetIdx, ctx) {
      if (!node) return "";
      switch (node.type) {
        case "lit":
          return node.value;
        case "ref": {
          const sIdx = getSheetIndex(node.sheet, sheetIdx);
          return evalCell(sIdx, node.ref);
        }
        case "range": {
          const sIdx = getSheetIndex(node.sheet, sheetIdx);
          const p1 = parseCellRef(node.start);
          const p2 = parseCellRef(node.end);
          if (!p1 || !p2) throw new CalcError("#REF!");
          const c1 = Math.min(p1.col, p2.col), c2 = Math.max(p1.col, p2.col);
          const r1 = Math.min(p1.row, p2.row), r2 = Math.max(p1.row, p2.row);
          const mat = [];
          for (let r = r1; r <= r2; r++) {
            const rowVals = [];
            for (let c = c1; c <= c2; c++) {
              rowVals.push(evalCell(sIdx, `${idxToCol(c)}${r + 1}`));
            }
            mat.push(rowVals);
          }
          return mat;
        }
        case "unary": {
          const v = toNum(evalAst(node.arg, sheetIdx, ctx));
          return node.op === "-" ? -v : v;
        }
        case "percent":
          return toNum(evalAst(node.arg, sheetIdx, ctx)) / 100;
        case "binop": {
          const l = evalAst(node.left, sheetIdx, ctx);
          const r = evalAst(node.right, sheetIdx, ctx);
          if (isErr(l)) throw new CalcError(l);
          if (isErr(r)) throw new CalcError(r);
          if (node.op === "&") return toStr(l) + toStr(r);
          if (node.op === "+") return toNum(l) + toNum(r);
          if (node.op === "-") return toNum(l) - toNum(r);
          if (node.op === "*") return toNum(l) * toNum(r);
          if (node.op === "/") {
            const d = toNum(r);
            if (d === 0) throw new CalcError("#DIV/0!");
            return toNum(l) / d;
          }
          if (node.op === "^") return toNum(l) ** toNum(r);
          if (["=", "<>", "<", "<=", ">", ">="].includes(node.op)) {
            const cmp = (typeof l === "number" && typeof r === "number")
              ? l - r
              : String(l).toLowerCase().localeCompare(String(r).toLowerCase());
            if (node.op === "=") return cmp === 0;
            if (node.op === "<>") return cmp !== 0;
            if (node.op === "<") return cmp < 0;
            if (node.op === "<=") return cmp <= 0;
            if (node.op === ">") return cmp > 0;
            if (node.op === ">=") return cmp >= 0;
          }
          throw new CalcError("#ERROR!");
        }
        case "call": {
          const fn = FUNCTIONS[node.name];
          if (!fn) throw new CalcError("#NAME?");
          return fn(node.args, (argNode) => evalAst(argNode, sheetIdx, ctx), ctx);
        }
        default:
          return "";
      }
    }

    for (let sIdx = 0; sIdx < sheets.length; sIdx++) {
      const cells = sheets[sIdx].cells || {};
      for (const ref of Object.keys(cells)) {
        evalCell(sIdx, ref);
      }
    }
  }

  window.AphelioEngine = {
    colToIdx,
    idxToCol,
    parseCellRef,
    shiftFormulaRefs,
    recalculateWorkbook,
    serialToDate,
    dateToSerial,
    AUTOCOMPLETE_LIST,
    FUNCTIONS,
    isErr,
  };
})();
