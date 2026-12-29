"""Assessments package: personality, skills, interests.

Stores one document per (user_id, type) in the `assessments` collection.
Partial answers are saved as the user goes; a submit computes the scores and
marks the assessment `completed`.
"""
