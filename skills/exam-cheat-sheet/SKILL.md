---
name: "exam-cheat-sheet"
description: "Build a dense, printable 2-page, 3-column exam cheat sheet PDF file from lecture slides, practice papers and their solutions, with each line marked by source and each formula given a symbol legend."
---
 
# Exam Cheat Sheet
 
The output is a letter-size PDF file, 2 pages, in 3 columns, meant to be printed for an open-note exam. If a previous cheat sheet exists, match its look.
 
## 1. Gather Materials Before Writing Anything
1. Read previous cheat sheets if they exist, for their styles and depths.
2. Read practice papers and their solutions. Note the exam format (duration, number of questions, how many to answer, word limits) and every topic or keyword the solutions list.
3. Read each lecture in scope. Pull out definitions, formulas, worked examples, key numbers and dates.
4. Compare the practice-paper topics with the lectures. For topics with no slides, search the web for standard sources (well-known papers, materials, textbook definitions). Every line written from those sources gets the "◆" marker.
5. Work every practice numerical question in code (Python 3 or anything else) and check the results against the solution. If the solution only works one case, compute the rest with the same formula and mark them "✎".
## 2. Structure
- Title, plus a one-line exam format.
- A source legend on page 1.
- One `h2` per lecture, with numbered `h3` subsections (7.1, 7.2...).
- Section "Practice paper, worked numbers": tables of the answers.
- Section "Essay bank": one ≤ word-limit outline per essay question, built from the solution keywords.
- Section "Exam traps": common mistakes (unit direction, which value to divide by, sign conventions).
- Use tables for comparisons (A vs B, shock × regime). Prose stays terse. Use arrows (→ ↑ ↓) freely.
## 3. Source Markers
- Unmarked: lecture slides or the official solution.
- `<span class="x">◆</span>`: outside source, not in the lectures.
- `<span class="c">✎</span>`: my own working, example or synthesis.
Put the marker at the start of the bullet, inside the sentence for one fact, or in the `h2` when it covers the whole section. Never present outside content as if it came from a lecture.
 
## 4. Formula Legends
Every `.f` formula box is followed by a `.lg` legend that defines each symbol, its units, and the direction of any rate or ratio (e.g., "E = USD per 1 foreign currency; ↑ = foreign currency appreciates"). If the same symbol means different things in two sections, say so in both legends.
 
## 5. Template
<details>
<summary>HTML Code Template</summary>

```html
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>COURSE Final Cheat Sheet</title>
  <style>
    /* Page and base text */
    @page {
      size: letter;
      margin: 0.32in;
    }
    * {
      box-sizing: border-box;
    }
    body {
      font-family: "DejaVu Sans", Arial, sans-serif;
      font-size: 7.6pt; /* lower in 0.2pt steps to fit, minimum 6.5pt */
      line-height: 1.25;
      margin: 0;
      color: #111;
    }
    .cols {
      column-count: 3;
      column-gap: 0.14in;
      column-rule: 0.5px solid #bbb;
    }
 
    /* Headings */
    h1 {
      font-size: 8.6pt;
      margin: 0 0 3px;
      color: #1f3a5f;
    }
    h2 {
      font-size: 7.4pt;
      background: #1f3a5f;
      color: #fff;
      padding: 2px 4px;
      margin: 4px 0 2px;
      break-after: avoid;
    }
    h3 {
      font-size: 6.9pt;
      color: #1f3a5f;
      margin: 3px 0 1px;
      border-bottom: 0.5px solid #1f3a5f;
      break-after: avoid;
    }
 
    /* Text and lists */
    p {
      margin: 1px 0;
    }
    ul,
    ol {
      margin: 1px 0 1px 10px;
      padding: 0;
    }
    li {
      margin: 0 0 0.5px;
    }
 
    /* Formula box and its symbol legend */
    .f {
      background: #eef3fa;
      border: 0.5px solid #9fb3cc;
      padding: 1.5px 3px;
      margin: 2px 0;
      font-family: "DejaVu Serif", serif;
      font-size: 7.9pt;
      text-align: center;
      break-inside: avoid;
    }
    .lg {
      font-size: 92%;
      color: #333;
      background: #f6f6f6;
      border-left: 2px solid #9fb3cc;
      padding: 0.5px 3px;
      margin: -1px 0 2px;
    }
 
    /* Takeaway box */
    .warn {
      background: #fff4e0;
      border-left: 2px solid #d98a00;
      padding: 1px 3px;
      margin: 2px 0;
    }
 
    /* Tables */
    table {
      border-collapse: collapse;
      width: 100%;
      margin: 2px 0;
      font-size: 7.1pt;
      break-inside: avoid;
    }
    th,
    td {
      border: 0.5px solid #999;
      padding: 0.5px 2px;
      text-align: center;
    }
    th {
      background: #dde6f2;
    }
 
    /* Source markers: .x = outside source, .c = own working */
    .x {
      color: #c25e00;
      font-weight: bold;
    }
    .c {
      color: #1a7f37;
      font-weight: bold;
    }
    h2 .x {
      color: #ffb35c;
    }
    h2 .c {
      color: #8ef0a4;
    }
 
    /* Source legend and essay outline boxes */
    .legend {
      border: 0.5px solid #999;
      padding: 1px 3px;
      margin: 2px 0;
      background: #fafafa;
    }
    .ess {
      border: 0.5px dashed #777;
      padding: 1.5px 3px;
      margin: 2px 0;
      break-inside: avoid;
    }
  </style>
</head>
<body>
  <div class="cols">
    <h1>COURSE — Final Test Cheat Sheet</h1>
    <p><b>Format:</b> DURATION · open note · N Qs, answer M · essays ≤W words, state word count.</p>
    <p class="legend">
      <b>Legend:</b> unmarked = lecture slides / solution ·
      <span class="x">◆</span> = outside source ·
      <span class="c">✎</span> = my own working — check before relying on it.
    </p>
 
    <h2>LECTURE N — Topic</h2>
    <h3>N.1 Subtopic</h3>
    <ul>
      <li>Point.</li>
    </ul>
    <div class="f">FORMULA</div>
    <div class="lg">SYMBOL = meaning (units, direction) · ...</div>
    <div class="warn"><b>Takeaway:</b> ...</div>
    <table>
      <tr>
        <th>A</th>
        <th>B</th>
      </tr>
      <tr>
        <td>...</td>
        <td>...</td>
      </tr>
    </table>
 
    <h2>PRACTICE PAPER — WORKED NUMBERS</h2>
 
    <h2><span class="c">✎</span> ESSAY BANK</h2>
    <div class="ess"><b>Q1 ...:</b> outline</div>
 
    <h2><span class="c">✎</span> EXAM TRAPS</h2>
  </div>
</body>
</html>
```
 
</details>

## 6. Render and Fit
1. Write the HTML code to the scratchpad.
2. Render with `chromium --headless --no-sandbox --disable-gpu --no-pdf-header-footer --print-to-pdf=OUT.pdf IN.html`. Use `google-chrome` with the same flags if that is the installed browser. Either one meets the `chromium` dependency in `~/.agents/deps.json`.
3. Check the page count with `pdfinfo OUT.pdf | grep Pages` or equivalents. The target is exactly 2 pages, with the second page mostly full.
4. Preview with `pdftoppm -r 70 -png OUT.pdf prev` or equivalents and look at both pages.
5. To fit if it runs over 2 pages, lower the body font size in 0.2pt steps (minimum 6.5pt), then trim prose. If page 2 is under half full, raise the font size. Never cut a formula or a worked answer to make it fit.
6. For bulk edits after the first draft, use a small Python 3 script that runs exact string replacements and asserts each match occurs once.
## 7. Deliver
- Send the PDF file to the user.
- In the reply, list what's on each page, any topic that had no slides (built from outside sources), and which numbers are "✎" rather than from the official solution.
- Recommend printing the earlier cheat sheet (e.g., the midterm's) as extra pages, rather than squeezing earlier material in, unless the practice papers test it.
