"""PDF report generation and the user's report history.

A report is a single PDF snapshot of the user's CareerIQ journey: profile,
all three assessments, top career matches, gap analysis against the #1 match,
a summary of saved roadmaps, and any mock interview scores. It is generated
on demand with reportlab (which is pure Python and needs no system packages).
"""
