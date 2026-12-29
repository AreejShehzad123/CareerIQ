"""Builds a CareerIQ PDF report from a plain-dict payload.

Separated from the service layer so it can be unit-tested with no DB.
"""
from datetime import datetime, timezone
from io import BytesIO
from typing import Any

from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import (
    HRFlowable,
    PageBreak,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

# Brand colours taken from the Flutter design A ("Clarity").
_BRAND = colors.HexColor("#4338CA")
_BRAND_DARK = colors.HexColor("#3730A3")
_BRAND_TINT = colors.HexColor("#EEF2FF")
_BORDER = colors.HexColor("#E2E8F0")
_TEXT = colors.HexColor("#0F172A")
_MUTED = colors.HexColor("#64748B")
_SUCCESS = colors.HexColor("#166534")
_WARNING = colors.HexColor("#92400E")


def _make_styles() -> dict:
    base = getSampleStyleSheet()
    return {
        "title": ParagraphStyle(
            "title",
            parent=base["Heading1"],
            fontName="Helvetica-Bold",
            fontSize=22,
            textColor=_BRAND_DARK,
            spaceAfter=4,
        ),
        "subtitle": ParagraphStyle(
            "subtitle",
            parent=base["Normal"],
            fontSize=10,
            textColor=_MUTED,
            spaceAfter=18,
        ),
        "h2": ParagraphStyle(
            "h2",
            parent=base["Heading2"],
            fontName="Helvetica-Bold",
            fontSize=14,
            textColor=_BRAND_DARK,
            spaceBefore=12,
            spaceAfter=6,
        ),
        "h3": ParagraphStyle(
            "h3",
            parent=base["Heading3"],
            fontName="Helvetica-Bold",
            fontSize=11,
            textColor=_TEXT,
            spaceBefore=8,
            spaceAfter=4,
        ),
        "body": ParagraphStyle(
            "body",
            parent=base["Normal"],
            fontSize=10,
            textColor=_TEXT,
            leading=14,
        ),
        "muted": ParagraphStyle(
            "muted",
            parent=base["Normal"],
            fontSize=9,
            textColor=_MUTED,
            leading=12,
        ),
        "bullet": ParagraphStyle(
            "bullet",
            parent=base["Normal"],
            fontSize=10,
            leftIndent=12,
            bulletIndent=0,
            textColor=_TEXT,
            leading=14,
        ),
    }


def _kv_table(rows: list[tuple[str, str]]) -> Table:
    """Simple two-column key/value table used all over the report."""
    data = [[k, v or "—"] for k, v in rows]
    tbl = Table(data, colWidths=[55 * mm, 110 * mm])
    tbl.setStyle(TableStyle([
        ("FONTNAME", (0, 0), (-1, -1), "Helvetica"),
        ("FONTSIZE", (0, 0), (-1, -1), 10),
        ("TEXTCOLOR", (0, 0), (0, -1), _MUTED),
        ("TEXTCOLOR", (1, 0), (1, -1), _TEXT),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("LINEBELOW", (0, 0), (-1, -2), 0.3, _BORDER),
    ]))
    return tbl


def _info_card(styles: dict, title: str, body: str) -> Table:
    inner = [
        [Paragraph(f"<b>{title}</b>", styles["body"])],
        [Paragraph(body, styles["body"])],
    ]
    tbl = Table(inner, colWidths=[165 * mm])
    tbl.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), _BRAND_TINT),
        ("BOX", (0, 0), (-1, -1), 0.4, _BORDER),
        ("LEFTPADDING", (0, 0), (-1, -1), 10),
        ("RIGHTPADDING", (0, 0), (-1, -1), 10),
        ("TOPPADDING", (0, 0), (-1, -1), 8),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 8),
    ]))
    return tbl


def _header_footer(canvas_, doc) -> None:
    canvas_.saveState()
    canvas_.setFillColor(_MUTED)
    canvas_.setFont("Helvetica", 8)
    canvas_.drawString(15 * mm, 10 * mm, "CareerIQ — personal career report")
    canvas_.drawRightString(A4[0] - 15 * mm, 10 * mm, f"Page {doc.page}")
    canvas_.restoreState()


def build_report_pdf(payload: dict[str, Any]) -> bytes:
    """Render the report payload to a PDF byte string."""
    styles = _make_styles()
    buffer = BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        leftMargin=18 * mm,
        rightMargin=18 * mm,
        topMargin=18 * mm,
        bottomMargin=18 * mm,
        title="CareerIQ personal career report",
        author=payload.get("user", {}).get("full_name") or "CareerIQ user",
    )

    story: list[Any] = []

    # ---- Cover
    user = payload.get("user", {})
    story.append(Paragraph("CareerIQ", styles["title"]))
    story.append(Paragraph(
        f"Personal career report for <b>{user.get('full_name', 'Student')}</b> · "
        f"generated {datetime.now(timezone.utc).strftime('%Y-%m-%d')}",
        styles["subtitle"],
    ))
    story.append(HRFlowable(width="100%", thickness=0.6, color=_BORDER, spaceBefore=0, spaceAfter=12))

    # ---- Profile
    story.append(Paragraph("1. Profile", styles["h2"]))
    rows = [
        ("Name", user.get("full_name", "")),
        ("Email", user.get("email", "")),
        ("Education level", user.get("education_level", "")),
        ("Field of study", user.get("field_of_study", "")),
    ]
    if user.get("city") or user.get("country"):
        rows.append(("Location", ", ".join(filter(None, [user.get("city"), user.get("country")]))))
    story.append(_kv_table(rows))
    story.append(Spacer(1, 10))

    # ---- Assessments summary
    story.append(Paragraph("2. Assessment results", styles["h2"]))

    pers = payload.get("personality") or {}
    if pers:
        story.append(Paragraph("Personality (MBTI-inspired)", styles["h3"]))
        rows = [
            ("Four-letter type", pers.get("type", "")),
            ("Assessment status", pers.get("status", "").replace("_", " ")),
        ]
        story.append(_kv_table(rows))
        dim = pers.get("dimensions") or []
        if dim:
            story.append(Spacer(1, 4))
            table = Table(
                [["Dimension", "Preference", "Strength"]] + [
                    [d["dimension"], d["winner"], f"{d['strength']}%"] for d in dim
                ],
                colWidths=[45 * mm, 45 * mm, 45 * mm],
            )
            table.setStyle(_simple_table_style())
            story.append(table)
        story.append(Spacer(1, 10))
    else:
        story.append(_info_card(styles, "Personality assessment not completed",
                                "The personality section will fill in automatically once you finish the assessment."))
        story.append(Spacer(1, 10))

    skills = payload.get("skills") or {}
    if skills:
        story.append(Paragraph("Skills", styles["h3"]))
        averages = skills.get("averages") or {}
        rows = [
            ("Rated skills", str(skills.get("rated_count", 0))),
            ("Technical average", f"{averages.get('technical', 0)} / 5"),
            ("Soft skills average", f"{averages.get('soft', 0)} / 5"),
        ]
        story.append(_kv_table(rows))
        strengths = skills.get("strengths") or []
        if strengths:
            story.append(Paragraph("Top strengths", styles["h3"]))
            for s in strengths[:6]:
                story.append(Paragraph(f"• <b>{s['name']}</b> — {s['level']}/5 ({s.get('category','')})",
                                       styles["bullet"]))
        gaps = skills.get("gaps") or []
        if gaps:
            story.append(Paragraph("Where to grow", styles["h3"]))
            for s in gaps[:6]:
                story.append(Paragraph(f"• {s['name']} — {s['level']}/5 ({s.get('category','')})",
                                       styles["bullet"]))
        story.append(Spacer(1, 10))
    else:
        story.append(_info_card(styles, "Skills assessment not completed",
                                "Rate your skills so this section shows a breakdown of strengths and gaps."))
        story.append(Spacer(1, 10))

    interests = payload.get("interests") or {}
    if interests:
        story.append(Paragraph("Interests (RIASEC)", styles["h3"]))
        story.append(_kv_table([
            ("Holland code", interests.get("holland_code", "")),
        ]))
        scores = interests.get("scores") or []
        if scores:
            table = Table(
                [["Theme", "Code", "Score"]] + [
                    [s["name"], s["code"], f"{s['percent']}%"] for s in scores
                ],
                colWidths=[70 * mm, 30 * mm, 35 * mm],
            )
            table.setStyle(_simple_table_style())
            story.append(table)
        story.append(Spacer(1, 10))
    else:
        story.append(_info_card(styles, "Interests assessment not completed",
                                "Complete the interests inventory to see your Holland code and theme scores."))
        story.append(Spacer(1, 10))

    # ---- Recommendations
    story.append(PageBreak())
    story.append(Paragraph("3. Top career matches", styles["h2"]))
    recs = payload.get("recommendations") or []
    if not recs:
        story.append(_info_card(styles, "No matches yet",
                                "Complete at least one assessment to see your ranked career matches."))
    else:
        data = [["#", "Career", "Field", "Match"]]
        for i, r in enumerate(recs[:10], start=1):
            data.append([str(i), r["title"], r.get("field", ""), f"{r['overall']}%"])
        tbl = Table(data, colWidths=[12 * mm, 70 * mm, 55 * mm, 25 * mm])
        tbl.setStyle(_simple_table_style(highlight_first_col=True))
        story.append(tbl)
    story.append(Spacer(1, 10))

    # ---- Gap analysis of top match
    gap = payload.get("gap_analysis")
    if gap:
        story.append(Paragraph("4. Skill gaps against your top match", styles["h2"]))
        story.append(Paragraph(
            f"<b>{gap['career']['title']}</b> — overall coverage: {gap.get('overall_coverage', 0)}%",
            styles["body"],
        ))
        story.append(Spacer(1, 4))
        rows = [["Skill", "You", "Required", "Priority"]]
        for item in gap.get("items", [])[:12]:
            rows.append([
                item["name"],
                f"{item['user_level']}/5",
                f"{item['required_level']}/5",
                item["priority"].capitalize(),
            ])
        tbl = Table(rows, colWidths=[75 * mm, 25 * mm, 35 * mm, 30 * mm])
        tbl.setStyle(_simple_table_style())
        story.append(tbl)
        story.append(Spacer(1, 10))

    # ---- Roadmaps
    roadmaps = payload.get("roadmaps") or []
    if roadmaps:
        story.append(Paragraph("5. Learning roadmaps", styles["h2"]))
        data = [["Career", "Steps done", "Total weeks"]]
        for r in roadmaps:
            data.append([
                r["career_title"],
                f"{r.get('steps_completed', 0)}/{r.get('steps_total', 0)}",
                str(r.get("total_weeks", 0)),
            ])
        tbl = Table(data, colWidths=[90 * mm, 40 * mm, 35 * mm])
        tbl.setStyle(_simple_table_style())
        story.append(tbl)
        story.append(Spacer(1, 10))

    # ---- Interviews
    interviews = payload.get("interviews") or []
    if interviews:
        story.append(Paragraph("6. Mock interview history", styles["h2"]))
        data = [["Date", "Questions", "Overall"]]
        for iv in interviews[:10]:
            created = iv.get("created_at") or ""
            created_short = created[:10] if isinstance(created, str) else ""
            data.append([
                created_short,
                str(iv.get("question_count", 0)),
                f"{iv['overall']}%" if iv.get("overall") is not None else "—",
            ])
        tbl = Table(data, colWidths=[35 * mm, 50 * mm, 35 * mm])
        tbl.setStyle(_simple_table_style())
        story.append(tbl)
        story.append(Spacer(1, 10))

    # ---- Footer note
    story.append(Spacer(1, 10))
    story.append(HRFlowable(width="100%", thickness=0.4, color=_BORDER))
    story.append(Paragraph(
        "This report is generated by CareerIQ from the user's own assessments and catalog data. "
        "It is intended as one input to career decisions, not as an endorsement of any specific role.",
        styles["muted"],
    ))

    doc.build(story, onFirstPage=_header_footer, onLaterPages=_header_footer)
    buffer.seek(0)
    return buffer.read()


def _simple_table_style(highlight_first_col: bool = False) -> TableStyle:
    cmds = [
        ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
        ("FONTSIZE", (0, 0), (-1, -1), 10),
        ("BACKGROUND", (0, 0), (-1, 0), _BRAND_TINT),
        ("TEXTCOLOR", (0, 0), (-1, 0), _BRAND_DARK),
        ("TOPPADDING", (0, 0), (-1, -1), 6),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
        ("GRID", (0, 0), (-1, -1), 0.3, _BORDER),
    ]
    if highlight_first_col:
        cmds.append(("ALIGN", (0, 1), (0, -1), "CENTER"))
        cmds.append(("FONTNAME", (0, 1), (0, -1), "Helvetica-Bold"))
    return TableStyle(cmds)
