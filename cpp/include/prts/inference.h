#pragma once

#include <string>
#include <vector>

namespace prts::inference {

struct Embedding {
    std::vector<float> values;
    int dimension;
};

/// ONNX Runtime inference engine for local model execution.
class InferenceEngine {
public:
    InferenceEngine() = default;
    ~InferenceEngine() = default;

    /// Load an ONNX model from path.
    bool load_model(const std::string& model_path);

    /// Generate text embedding for RAG / memory.
    Embedding embed(const std::string& text);

    /// Run inference on input tokens, return output tokens.
    std::vector<int> generate(const std::vector<int>& input_ids, int max_tokens);

    bool is_loaded() const { return loaded_; }

private:
    bool loaded_ = false;
};

} // namespace prts::inference
