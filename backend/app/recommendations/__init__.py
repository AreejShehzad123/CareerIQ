"""Career recommendations: explainable scoring, ranking and caching.

Scoring weights (re-normalised when a component is missing):
    skills       40
    personality  25
    interests    25
    interview    10  (reserved for phase 7; absent components are dropped
                      and the remaining weights are re-normalised to 100%)

This module NEVER imports from numerology. Numerology is a separate traditional
feature and is not an input to career recommendations.
"""
