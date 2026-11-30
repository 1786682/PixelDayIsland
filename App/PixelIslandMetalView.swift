import MetalKit
import SwiftUI
import simd

struct WorldUniforms {
    var size: SIMD2<Float>
    var isInWorld: Float
    var nightFactor: Float
}

struct BloomUniforms {
    var dir: SIMD2<Float>
}

struct CompositeUniforms {
    var logicSize: SIMD2<Float>
    var lensX: Float
    var lensY: Float
    var lensR: Float
    var stretch: SIMD2<Float>
    var dreamMix: Float
}

final class IslandEngineState: ObservableObject {
    @Published var logicX: Double = 23.0
    @Published var isLiveMode: Bool = false
    @Published var isDragging: Bool = false
    @Published var stretch: SIMD2<Float> = SIMD2<Float>(1.0, 1.0)
    @Published var dragTiltY: Float = 0.0

    var targetX: Double? = nil
    var vx: Double = 0
    var vStretch: SIMD2<Float> = .zero
    var walkPhase: Double = 0
    var autoPlay: Bool = false
}

struct PixelIslandMetalView: UIViewRepresentable {
    @ObservedObject var state: IslandEngineState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    final class Coordinator: NSObject, MTKViewDelegate {
        private let state: IslandEngineState
        private let renderer = PixelSceneRenderer()
        private let device: MTLDevice?
        private let queue: MTLCommandQueue?

        private var psoWorld: MTLRenderPipelineState?
        private var psoBloom: MTLRenderPipelineState?
        private var psoComp: MTLRenderPipelineState?

        private var texOutAlbedo: MTLTexture?
        private var texOutEmit: MTLTexture?
        private var texInAlbedo: MTLTexture?
        private var texInEmit: MTLTexture?

        private var fboOutLit: MTLTexture?
        private var fboInLit: MTLTexture?
        private var fboBloomTmp: MTLTexture?
        private var fboOutBloom: MTLTexture?
        private var fboInBloom: MTLTexture?

        private var lastTime = CACurrentMediaTime()

        init(state: IslandEngineState) {
            self.state = state
            self.device = MTLCreateSystemDefaultDevice()
            self.queue = device?.makeCommandQueue()
            super.init()
            setupMetal()
        }

        private func makeTex(usage: MTLTextureUsage) -> MTLTexture? {
            guard let device else { return nil }
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: PixelSceneRenderer.PW,
                height: PixelSceneRenderer.PH,
                mipmapped: false
            )
            desc.usage = usage
            return device.makeTexture(descriptor: desc)
        }

        private func setupMetal() {
            guard let device, let lib = device.makeDefaultLibrary() else { return }

            let makePSO = { (fragName: String, format: MTLPixelFormat) -> MTLRenderPipelineState? in
                let desc = MTLRenderPipelineDescriptor()
                desc.vertexFunction = lib.makeFunction(name: "quadVertex")
                desc.fragmentFunction = lib.makeFunction(name: fragName)
                desc.colorAttachments[0].pixelFormat = format
                return try? device.makeRenderPipelineState(descriptor: desc)
            }

            psoWorld = makePSO("worldFragment", .rgba8Unorm)
            psoBloom = makePSO("bloomFragment", .rgba8Unorm)
            psoComp  = makePSO("compositeFragment", .bgra8Unorm)

            texOutAlbedo = makeTex(usage: .shaderRead)
            texOutEmit   = makeTex(usage: .shaderRead)
            texInAlbedo  = makeTex(usage: .shaderRead)
            texInEmit    = makeTex(usage: .shaderRead)

            fboOutLit   = makeTex(usage: [.shaderRead, .renderTarget])
            fboInLit    = makeTex(usage: [.shaderRead, .renderTarget])
            fboBloomTmp = makeTex(usage: [.shaderRead, .renderTarget])
            fboOutBloom = makeTex(usage: [.shaderRead, .renderTarget])
            fboInBloom  = makeTex(usage: [.shaderRead, .renderTarget])
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let queue,
                  let drawable = view.currentDrawable,
                  let psoWorld, let psoBloom, let psoComp,
                  let texOutAlbedo, let texOutEmit, let texInAlbedo, let texInEmit,
                  let fboOutLit, let fboInLit, let fboBloomTmp, let fboOutBloom, let fboInBloom,
                  let cmd = queue.makeCommandBuffer()
            else { return }

            let now = CACurrentMediaTime()
            let dt = min(0.05, now - lastTime)
            lastTime = now

            if !state.isDragging {
                if state.isLiveMode {
                    let liveX = DaySchedule.logicX(for: Date())
                    let d = DaySchedule.periodicDelta(from: state.logicX, to: liveX)
                    state.logicX = DaySchedule.wrapX(state.logicX + d * min(1.0, dt * 6.0))
                    state.vx = 0
                } else if state.autoPlay {
                    state.vx += (7.5 - state.vx) * min(1.0, dt * 6.0)
                    state.logicX = DaySchedule.wrapX(state.logicX + state.vx * dt)
                } else if let target = state.targetX {
                    let d = DaySchedule.periodicDelta(from: state.logicX, to: target)
                    if abs(d) < 0.06 && abs(state.vx) < 0.4 {
                        state.logicX = target
                        state.vx = 0
                        state.targetX = nil
                    } else {
                        state.vx += d * 14.0 * dt
                        state.vx *= pow(0.06, dt)
                        state.logicX = DaySchedule.wrapX(state.logicX + state.vx * dt)
                    }
                } else {
                    state.vx *= pow(0.018, dt)
                    state.logicX = DaySchedule.wrapX(state.logicX + state.vx * dt)
                }

                let speed = Float(abs(state.vx))
                let tSX: Float = 1.0 + min(0.16, speed * 0.0036)
                let tSY: Float = 1.0 - min(0.10, speed * 0.0022)
                let k: Float = 155.0
                let damp: Float = 11.5
                state.vStretch.x += ((tSX - state.stretch.x) * k - state.vStretch.x * damp) * Float(dt)
                state.vStretch.y += ((tSY - state.stretch.y) * k - state.vStretch.y * damp) * Float(dt)
                state.stretch.x = max(0.78, min(1.28, state.stretch.x + state.vStretch.x * Float(dt)))
                state.stretch.y = max(0.78, min(1.28, state.stretch.y + state.vStretch.y * Float(dt)))
            }

            let speed = abs(state.vx)
            let isMoving = speed > 1.0
            if isMoving { state.walkPhase += speed * dt * 0.62 }

            renderer.render(logicX: state.logicX, timeSec: now, isMoving: isMoving, walkPhase: state.walkPhase)

            let region = MTLRegionMake2D(0, 0, PixelSceneRenderer.PW, PixelSceneRenderer.PH)
            let bpr = PixelSceneRenderer.PW * 4
            texOutAlbedo.replace(region: region, mipmapLevel: 0, withBytes: renderer.outAlbedo, bytesPerRow: bpr)
            texOutEmit.replace(region: region, mipmapLevel: 0, withBytes: renderer.outEmit, bytesPerRow: bpr)
            texInAlbedo.replace(region: region, mipmapLevel: 0, withBytes: renderer.inAlbedo, bytesPerRow: bpr)
            texInEmit.replace(region: region, mipmapLevel: 0, withBytes: renderer.inEmit, bytesPerRow: bpr)

            let mins = DaySchedule.minutes(at: state.logicX)
            let nightFactor = Float(max(0, min(1, (mins - 1110) / 260)))
            let dreamMix = Float(max(0, min(1, (mins - 1350) / 40)))

            encodeWorldPass(cmd: cmd, pso: psoWorld, target: fboOutLit, albedo: texOutAlbedo, emit: texOutEmit, isInWorld: 0, nightFactor: nightFactor)
            encodeWorldPass(cmd: cmd, pso: psoWorld, target: fboInLit,  albedo: texInAlbedo,  emit: texInEmit,  isInWorld: 1, nightFactor: nightFactor)

            encodeBloom(cmd: cmd, pso: psoBloom, src: texOutEmit, tmp: fboBloomTmp, dst: fboOutBloom)
            encodeBloom(cmd: cmd, pso: psoBloom, src: texInEmit,  tmp: fboBloomTmp, dst: fboInBloom)

            if let rpd = view.currentRenderPassDescriptor,
               let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) {
                enc.setRenderPipelineState(psoComp)
                enc.setFragmentTexture(fboOutLit, index: 0)
                enc.setFragmentTexture(fboInLit, index: 1)
                enc.setFragmentTexture(fboOutBloom, index: 2)
                enc.setFragmentTexture(fboInBloom, index: 3)
                var u = CompositeUniforms(
                    logicSize: SIMD2<Float>(Float(DaySchedule.logicWidth), Float(DaySchedule.logicHeight)),
                    lensX: Float(state.logicX),
                    lensY: 25.0 + state.dragTiltY,
                    lensR: 23.8,
                    stretch: state.stretch,
                    dreamMix: dreamMix
                )
                enc.setFragmentBytes(&u, length: MemoryLayout<CompositeUniforms>.stride, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                enc.endEncoding()
            }

            cmd.present(drawable)
            cmd.commit()
        }

        private func encodeWorldPass(cmd: MTLCommandBuffer, pso: MTLRenderPipelineState, target: MTLTexture, albedo: MTLTexture, emit: MTLTexture, isInWorld: Float, nightFactor: Float) {
            let rpd = MTLRenderPassDescriptor()
            rpd.colorAttachments[0].texture = target
            rpd.colorAttachments[0].loadAction = .dontCare
            rpd.colorAttachments[0].storeAction = .store
            guard let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) else { return }
            enc.setRenderPipelineState(pso)
            enc.setFragmentTexture(albedo, index: 0)
            enc.setFragmentTexture(emit, index: 1)
            var u = WorldUniforms(
                size: SIMD2<Float>(Float(PixelSceneRenderer.PW), Float(PixelSceneRenderer.PH)),
                isInWorld: isInWorld,
                nightFactor: nightFactor
            )
            enc.setFragmentBytes(&u, length: MemoryLayout<WorldUniforms>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            enc.endEncoding()
        }

        private func encodeBloom(cmd: MTLCommandBuffer, pso: MTLRenderPipelineState, src: MTLTexture, tmp: MTLTexture, dst: MTLTexture) {
            let pw = Float(PixelSceneRenderer.PW)
            let ph = Float(PixelSceneRenderer.PH)
            for (inTex, outTex, dir) in [
                (src, tmp, SIMD2<Float>(1.0 / pw, 0)),
                (tmp, dst, SIMD2<Float>(0, 1.0 / ph))
            ] {
                let rpd = MTLRenderPassDescriptor()
                rpd.colorAttachments[0].texture = outTex
                rpd.colorAttachments[0].loadAction = .dontCare
                rpd.colorAttachments[0].storeAction = .store
                guard let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) else { continue }
                enc.setRenderPipelineState(pso)
                enc.setFragmentTexture(inTex, index: 0)
                var u = BloomUniforms(dir: dir)
                enc.setFragmentBytes(&u, length: MemoryLayout<BloomUniforms>.stride, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                enc.endEncoding()
            }
        }
    }
}