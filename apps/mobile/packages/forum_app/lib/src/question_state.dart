import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

bool isQuestionFeed(String sort) => sort == 'solved' || sort == 'unsolved';

/// A confirmed owner action, only delivered to pages retained in this session.
final questionChangeProvider = StateProvider<QuestionChange?>((ref) {
  ref.watch(offlineCacheEpochProvider);
  return null;
});

class QuestionChange {
  const QuestionChange(this.topicId, this.solved);

  final int topicId;
  final bool solved;

  TopicPayload update(TopicPayload topic) {
    if (topic.id == topicId && topic.contentType == 1) {
      return topic.copyWith(solved: solved);
    }
    final quote = topic.quotedTopic;
    if (quote != null && quote.id == topicId && !quote.unavailable) {
      return topic.copyWith(quotedTopic: quote.copyWith(solved: solved));
    }
    return topic;
  }

  void applyTo(List<TopicPayload> topics, String sort) {
    if (isQuestionFeed(sort) && solved != (sort == 'solved')) {
      topics.removeWhere((t) => t.id == topicId && t.contentType == 1);
    }
    for (var i = 0; i < topics.length; i++) {
      topics[i] = update(topics[i]);
    }
  }
}
