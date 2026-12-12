final class Box {
    var value = 0
}

actor Sink {
    private var boxes: [Box] = []
    func keep(_ box: Box) { boxes.append(box) }
}

func share(with sink: Sink) async {
    let box = Box()
    await sink.keep(box)
    box.value += 1
}
