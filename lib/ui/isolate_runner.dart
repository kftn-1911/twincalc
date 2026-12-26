/// Runs heavy calculations in a separate isolate that AC can kill.
library;

import 'dart:isolate';
import '../device/device.dart';
import '../engine/dec.dart';
import '../engine/eval.dart';

class IsolateRunner implements Runner {
  Isolate? _isolate;
  ReceivePort? _port;
  int _ticket = 0;

  @override
  void start<R>(Env env, Job<R> job, void Function(JobResult<R>) done) {
    final ticket = ++_ticket;
    final port = _port = ReceivePort();
    port.listen((m) {
      if (ticket != _ticket) return;
      _finish();
      // Anything but a result means that the isolate died unexpectedly.
      done(m is JobResult<R> ? m : JobResult<R>(env, null, CalcErr.timeout));
    });
    _spawn(port.sendPort, env, job).then((i) {
      if (ticket == _ticket && _port == port) {
        _isolate = i;
      } else {
        i.kill(priority: Isolate.immediate);
      }
    }, onError: (Object _) => port.sendPort.send(null));
  }

  // Static, so that the closure sent to the isolate captures only its data.
  static Future<Isolate> _spawn<R>(SendPort reply, Env env, Job<R> job) =>
      Isolate.spawn(_entry, () => Isolate.exit(reply, runJob<R>(env, job)),
          onError: reply);

  static void _entry(void Function() work) => work();

  void _finish() {
    _port?.close();
    _port = null;
    _isolate = null;
  }

  @override
  void cancel() {
    _ticket++;
    _isolate?.kill(priority: Isolate.immediate);
    _finish();
  }
}
