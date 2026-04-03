import 'package:flutter/material.dart';
import '../services/backend_api.dart';
import '../services/app_session.dart';
import '../services/listen_stats_service.dart';

class MePage extends StatefulWidget {
  const MePage({super.key});

  @override
  State<MePage> createState() => _MePageState();
}

class _MePageState extends State<MePage> {
  final BackendApi _api = BackendApi();

  String _fmtListenDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    if (h > 0) {
      return '$h小时${m.toString().padLeft(2, '0')}分${s.toString().padLeft(2, '0')}秒';
    }
    return '${m.toString().padLeft(2, '0')}分${s.toString().padLeft(2, '0')}秒';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ValueListenableBuilder<String?>(
        valueListenable: AppSession.tokenNotifier,
        builder: (context, token, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: token == null
                ? Column(
                    children: [
                      _AuthCard(
                        title: '登录',
                        buttonText: '立即登录',
                        onSubmit: (username, password, _) async {
                          final t = await _api.login(username, password);
                          await AppSession.setLogin(t, username);
                          return t;
                        },
                      ),
                      const SizedBox(height: 12),
                      _AuthCard(
                        title: '注册',
                        buttonText: '立即注册',
                        requireNickname: true,
                        onSubmit: (username, password, nickname) =>
                            _api.register(username, password, nickname),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1E27),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ValueListenableBuilder<String?>(
                          valueListenable: AppSession.usernameNotifier,
                          builder: (context, username, __) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('已登录', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              Text('当前账号：${username ?? '-'}'),
                              const SizedBox(height: 6),
                              ValueListenableBuilder<int>(
                                valueListenable: ListenStatsService.instance.totalSeconds,
                                builder: (context, sec, __) =>
                                    Text('听歌总时长：${_fmtListenDuration(sec)}'),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 36,
                                child: ElevatedButton(
                                  onPressed: AppSession.logout,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: Colors.black,
                                  ),
                                  child: const Text('退出登录'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  final String title;
  final String buttonText;
  final bool requireNickname;
  final Future<dynamic> Function(String username, String password, String nickname) onSubmit;
  const _AuthCard({
    required this.title,
    required this.buttonText,
    required this.onSubmit,
    this.requireNickname = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E27),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('账号体系入口', style: TextStyle(fontSize: 13, color: Color(0xFFB8BDD0))),
          const SizedBox(height: 10),
          _AuthForm(
            title: title,
            buttonText: buttonText,
            requireNickname: requireNickname,
            onSubmit: onSubmit,
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 16, color: Color(0xFFB8BDD0)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$title 后端接口：/api/v1/auth/${title == '登录' ? 'login' : 'register'}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFB8BDD0)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AuthForm extends StatefulWidget {
  final String title;
  final String buttonText;
  final bool requireNickname;
  final Future<dynamic> Function(String username, String password, String nickname) onSubmit;
  const _AuthForm({
    required this.title,
    required this.buttonText,
    required this.requireNickname,
    required this.onSubmit,
  });

  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _nickname = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_username.text.trim().isEmpty || _password.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入账号和密码')),
      );
      return;
    }
    if (widget.requireNickname && _nickname.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入昵称')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.onSubmit(
        _username.text.trim(),
        _password.text.trim(),
        _nickname.text.trim(),
      );
      final tips = widget.title == '登录' ? '登录成功' : '注册成功';
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tips)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.title}失败：$e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _username,
          decoration: const InputDecoration(
            isDense: true,
            hintText: '请输入账号',
            filled: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: const InputDecoration(
            isDense: true,
            hintText: '请输入密码',
            filled: true,
          ),
        ),
        if (widget.requireNickname) ...[
          const SizedBox(height: 8),
          TextField(
            controller: _nickname,
            decoration: const InputDecoration(
              isDense: true,
              hintText: '请输入昵称',
              filled: true,
            ),
          ),
        ],
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ElevatedButton(
            onPressed: _loading ? null : _submit,
            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.buttonText),
          ),
        ),
      ],
    );
  }
}
