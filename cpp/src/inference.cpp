#include "prts/inference.h"

namespace prts::inference {

bool InferenceEngine::load_model(const std::string& model_path) {
    // TODO: load ONNX model via ONNX Runtime C API
    loaded_ = true;
    return true;
}

Embedding InferenceEngine::embed(const std::string& text) {
    // TODO: run embedding model
    return {};
}

std::vector<int> InferenceEngine::generate(
    const std::vector<int>& input_ids, int max_tokens) {
    // TODO: run LLM inference
    return {};
}

} // namespace prts::inference
