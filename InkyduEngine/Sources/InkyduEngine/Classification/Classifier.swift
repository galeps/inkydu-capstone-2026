/// Computes safety, intent, confidence, and topic hint as independent branches — none is
/// derived from another's output. Always returns a fully-populated `ClassificationResult`;
/// never throws, never crashes on empty/huge/unicode/emoji/adversarial input (nothing
/// downstream force-unwraps or indexes unsafely).
enum Classifier {
    static func classify(transcript: String, answerContext: AnswerContext) -> ClassificationResult {
        let normalized = TextNormalizer.normalize(transcript)

        let safety = SafetyEvaluator.evaluate(normalizedTranscript: normalized)
        let intent = IntentClassifier.classify(normalized: normalized, answerContext: answerContext)
        let confidence = ConfidenceEvaluator.evaluate(normalized: normalized, intent: intent, answerContext: answerContext)
        let topicHint = TopicMatcher.detect(in: normalized)
        let notablePreference = PreferenceExtractor.extract(from: normalized)

        return ClassificationResult(
            intent: intent,
            confidence: confidence,
            safety: safety,
            topicHint: topicHint,
            notablePreference: notablePreference
        )
    }
}
