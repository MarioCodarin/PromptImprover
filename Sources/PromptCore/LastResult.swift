/// Remembers the last computed value, so a view that redraws with the same input does not
/// rebuild it.
public final class LastResult<Input: Equatable, Output> {
    private var last: (input: Input, output: Output)?

    public init() {}

    public func value(for input: Input, _ build: (Input) -> Output) -> Output {
        if let last, last.input == input { return last.output }
        let output = build(input)
        last = (input, output)
        return output
    }
}
