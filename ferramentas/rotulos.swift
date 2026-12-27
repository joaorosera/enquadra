// Lista tudo que o classificador da Apple reconhece. Serve pra manter Nomes.swift em dia.
import Vision
let r = VNClassifyImageRequest()
print((try r.supportedIdentifiers()).joined(separator: "\n"))
