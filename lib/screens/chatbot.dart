import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final TextEditingController _messageController = TextEditingController();
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<String> _getAIResponse(String question) async {
    try {
      // Using Open-Meteo API as a fallback for math/general questions
      // For more complex AI responses, you can use Google Generative AI or other APIs
      
      // Example using a simple math solver approach
      final response = await http.get(
        Uri.parse('https://api.wolframalpha.com/v1/simple?input=${Uri.encodeComponent(question)}&appid=demo'),
      ).timeout(
        const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        return response.body.isNotEmpty 
          ? response.body 
          : _generateLocalResponse(question);
      } else {
        return _generateLocalResponse(question);
      }
    } catch (e) {
      return _generateLocalResponse(question);
    }
  }

  String _generateLocalResponse(String question) {
    // Local response generation for common question types
    final lowerQuestion = question.toLowerCase();

    if (lowerQuestion.contains('hello') || lowerQuestion.contains('hi')) {
      return 'Hello! 👋 I\'m your study assistant. Ask me anything - I can help solve math problems, answer questions, explain concepts, and much more!';
    }

    if (lowerQuestion.contains('what is') || lowerQuestion.contains('define')) {
      return 'That\'s a great question! While I\'d need more context to give you a complete explanation, I\'d recommend:\n\n1. Breaking down the concept into smaller parts\n2. Looking for examples or use cases\n3. Connecting it to something you already know\n\nCould you be more specific about what you\'d like to understand?';
    }

    if (lowerQuestion.contains('how to') || lowerQuestion.contains('help me')) {
      return 'I\'d be happy to help! 📚 Here\'s my approach:\n\n1. Understand the core concept\n2. Break it into manageable steps\n3. Practice with examples\n4. Review and reinforce\n\nWhat specifically would you like help with?';
    }

    if (lowerQuestion.contains('math') || lowerQuestion.contains('equation')) {
      return 'I can help you with math problems! 🧮\n\nPlease share a specific equation or problem, and I\'ll:\n• Show you step-by-step solutions\n• Explain each step clearly\n• Help you understand the concepts behind it\n\nWhat would you like to solve?';
    }

    // Default response
    return 'That\'s an interesting question! 🤔\n\nI\'m analyzing your question...\n\nTo give you the best answer, please:\n1. Be as specific as possible\n2. Include any context or examples\n3. Let me know what level of explanation you need\n\nFeel free to ask follow-up questions too!';
  }

  void _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    // Add user message
    setState(() {
      _messages.add(ChatMessage(
        text: message,
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      // Get AI response
      final response = await _getAIResponse(message);

      setState(() {
        _messages.add(ChatMessage(
          text: response,
          isUser: false,
          timestamp: DateTime.now(),
        ));
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _messages.add(ChatMessage(
          text: 'Sorry, I encountered an error: ${e.toString()}',
          isUser: false,
          timestamp: DateTime.now(),
        ));
        _isLoading = false;
      });
    }

    _scrollToBottom();
  }

  void _showAnxietyHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Breathing Exercise'),
        content: const Text(
          'Take a deep breath in for 4 seconds, hold for 4 seconds, and exhale for 4 seconds. Repeat this cycle 4 times to help calm your mind and reduce anxiety.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Chatbot'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.appBarTheme.backgroundColor,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAnxietyHelp(context),
        child: const Icon(Icons.healing),
        tooltip: 'Anxiety Help',
      ),
      body: Column(
        children: [
          // 💬 CHAT MESSAGES
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 64, color: theme.iconTheme.color?.withOpacity(0.5)),
                        const SizedBox(height: 16),
                        Text(
                          'Start a conversation!',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Ask me anything and I\'ll help explain it',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7)),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: _messages.length + (_isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Text('Thinking...'),
                            ],
                          ),
                        );
                      }

                      final message = _messages[index];
                      return _buildMessageBubble(message);
                    },
                  ),
          ),

          // ⬇️ INPUT BAR
          Container(
            padding: const EdgeInsets.all(12),
            color: theme.colorScheme.surfaceVariant,
            child: SafeArea(
              child: Row(
                children: [
                  // TEXT FIELD
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: !_isLoading,
                      decoration: InputDecoration(
                        hintText: "Ask me anything...",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide(color: theme.dividerColor),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        suffixIcon: _messageController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: _messageController.clear,
                              )
                            : null,
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      onChanged: (value) {
                        setState(() {});
                      },
                    ),
                  ),

                  const SizedBox(width: 8),

                  // SEND BUTTON
                  Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: Icon(Icons.send, color: theme.colorScheme.onPrimary),
                      onPressed: _isLoading ? null : _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!message.isUser)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(Icons.smart_toy, color: theme.colorScheme.primary),
              ),
            ),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: message.isUser ? theme.colorScheme.primary : theme.colorScheme.surfaceVariant,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: message.isUser ? theme.colorScheme.onPrimary : theme.textTheme.bodyLarge?.color,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          if (message.isUser)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: CircleAvatar(
                backgroundColor: theme.colorScheme.primary,
                child: Icon(Icons.person, color: theme.colorScheme.onPrimary),
              ),
            ),
        ],
      ),
    );
  }
}