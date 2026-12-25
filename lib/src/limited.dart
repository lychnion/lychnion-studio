import 'dart:async';
import 'dart:io';
import 'dart:isolate';

// Pages and PDFs come from the web, and a small one can be made to keep a
// reader busy for hours or fill the memory. So reading runs in an isolate of
// its own that is stopped when it takes too long or too much memory.

/// Why the work was stopped.
enum Stopped {
  time,
  memory,

  /// It failed with an error of its own, or ended without an answer.
  failed,
}

/// The work of [runLimited] was stopped.
class WorkStopped implements Exception {
  const WorkStopped(this.why);
  final Stopped why;
  @override
  String toString() => 'WorkStopped: ${why.name}';
}

/// What [work], a top-level function, makes of [job], in an isolate of its
/// own. Throws [WorkStopped] when it takes longer than [time], when the
/// program's memory grows by more than [memoryBytes] meanwhile, or when it
/// fails. The memory is that of the whole program: do not run two at once.
Future<R> runLimited<J, R>(
  R Function(J) work,
  J job, {
  required Duration time,
  required int memoryBytes,
}) async {
  final port = ReceivePort();
  final result = Completer<R>();
  // It can fail before the isolate has started and anybody waits for it.
  result.future.ignore();
  void stop(Stopped why) {
    if (!result.isCompleted) result.completeError(WorkStopped(why));
  }

  port.listen((message) {
    if (message is _Answer<R>) {
      if (!result.isCompleted) result.complete(message.value);
    } else {
      stop(Stopped.failed);
    }
  });
  Isolate? worker;
  final memory = ProcessInfo.currentRss;
  // Dart cannot limit the memory of an isolate, so this looks at it.
  final watch = Timer.periodic(const Duration(milliseconds: 20), (_) {
    if (ProcessInfo.currentRss - memory > memoryBytes) {
      worker?.kill(priority: Isolate.immediate);
      stop(Stopped.memory);
    }
  });
  final deadline = Timer(time, () {
    worker?.kill(priority: Isolate.immediate);
    stop(Stopped.time);
  });
  try {
    worker = await Isolate.spawn(
      _work<J, R>,
      (port.sendPort, work, job),
      onError: port.sendPort,
      onExit: port.sendPort,
    );
    return await result.future;
  } finally {
    watch.cancel();
    deadline.cancel();
    worker?.kill(priority: Isolate.immediate);
    port.close();
  }
}

class _Answer<R> {
  const _Answer(this.value);
  final R value;
}

void _work<J, R>((SendPort, R Function(J), J) all) {
  final (port, work, job) = all;
  Isolate.exit(port, _Answer<R>(work(job)));
}
