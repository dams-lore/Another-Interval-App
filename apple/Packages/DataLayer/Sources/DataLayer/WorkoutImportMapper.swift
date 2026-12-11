import Foundation
import Domain
import Backend

/// DTO de l'IA → entité `Workout` (le schéma externe ne fuit jamais hors de Backend / DataLayer).
public enum WorkoutImportMapper {
    public static func workout(from dto: WorkoutImportDTO, defaultName: String, now: Date) throws -> Workout {
        var workout = try build(from: dto, defaultName: defaultName, now: now)
        // Mode binôme : seulement quand « You go, I go » est écrit explicitement (nom ou titre d'une partie).
        let titles = (dto.parts ?? []).compactMap(\.title) + (dto.variants ?? []).flatMap { $0.parts.compactMap(\.title) }
        if ([workout.name] + titles).contains(where: Workout.announcesPartnerWork) { workout.partnerMode = true }
        return workout
    }

    private static func build(from dto: WorkoutImportDTO, defaultName: String, now: Date) throws -> Workout {
        let trimmedName = dto.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = trimmedName.isEmpty ? defaultName : trimmedName

        // Plusieurs niveaux (RX, Inter +…) : chacun devient une variante ; le premier est appliqué par défaut.
        if let dtoVariants = dto.variants, dtoVariants.count > 1, dtoVariants.allSatisfy({ !$0.parts.isEmpty }) {
            let variants = try dtoVariants.map { variant -> WorkoutVariant in
                let parts = try variant.parts.map(part(from:))
                let label = variant.label.trimmingCharacters(in: .whitespacesAndNewlines)
                return WorkoutVariant(
                    label: label.isEmpty ? "Niveau" : label,
                    format: parts[0].format, steps: parts[0].steps, capTime: parts[0].capTime,
                    rounds: parts[0].rounds, intervalSeconds: parts[0].intervalSeconds,
                    followingParts: Array(parts.dropFirst())
                )
            }
            return Workout(
                name: name, format: variants[0].format, steps: variants[0].steps, capTime: variants[0].capTime,
                rounds: variants[0].rounds, intervalSeconds: variants[0].intervalSeconds,
                followingParts: variants[0].followingParts, variants: variants, variantIndex: 0,
                source: .photoImport, createdAt: now, updatedAt: now
            )
        }

        // Séance composite : la première partie remplit les champs de la séance, les autres vont dans `followingParts`.
        if let dtoParts = dto.parts, !dtoParts.isEmpty {
            let parts = try dtoParts.map(part(from:))
            let first = parts[0]
            return Workout(
                name: name,
                format: first.format,
                steps: first.steps,
                capTime: first.capTime,
                rounds: first.rounds,
                intervalSeconds: first.intervalSeconds,
                followingParts: Array(parts.dropFirst()),
                source: .photoImport,
                createdAt: now,
                updatedAt: now
            )
        }

        let flat = try part(from: WorkoutImportDTO.PartDTO(
            format: dto.format, capTime: dto.capTime, rounds: dto.rounds, intervalSeconds: dto.intervalSeconds, steps: dto.steps
        ))
        return Workout(
            name: name,
            format: flat.format,
            steps: flat.steps,
            capTime: flat.capTime,
            rounds: flat.rounds,
            intervalSeconds: flat.intervalSeconds,
            source: .photoImport,
            createdAt: now,
            updatedAt: now
        )
    }

    private static func part(from dto: WorkoutImportDTO.PartDTO) throws -> WorkoutPart {
        let format: WorkoutFormat
        switch dto.format {
        case "for_time": format = .forTime
        case "amrap": format = .amrap
        case "intervals": format = .intervals
        case "emom": format = .emom
        default: throw DomainError.validation("Format de séance inconnu : « \(dto.format) ».")
        }

        let steps = try dto.steps.map { step -> Step in
            guard let type = StepType(rawValue: step.type) else {
                throw DomainError.validation("Type de bloc inconnu : « \(step.type) ».")
            }
            var value = step.value
            var unit = step.unit
            // Les blocs chronométrés sont stockés en secondes dans le Domain.
            if type == .time, unit == "min" {
                value *= 60
                unit = "s"
            }
            var intensity: Intensity?
            if let raw = step.intensityReference, let reference = IntensityReference(rawValue: raw),
               let percent = step.intensityPercent, percent > 0 {
                intensity = Intensity(reference: reference, percent: percent)
            }
            let restRule: RestRule? = step.restFactor.flatMap { $0 > 0 ? RestRule.proportional(factor: $0) : nil }
            return Step(
                type: type, movement: step.movement, value: value, unit: unit, weight: step.weight, notes: step.notes,
                intensity: intensity, restRule: restRule,
                startOffset: step.startSeconds.flatMap { $0 > 0 ? $0 : nil },
                progression: step.progression.flatMap { $0 != 0 ? $0 : nil },
                alternateValue: step.altValue.flatMap { $0 > 0 ? $0 : nil },
                repeatCount: step.repeatCount.map { Int($0.rounded()) }.flatMap { $0 > 1 ? $0 : nil }
            )
        }

        let title = dto.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        return WorkoutPart(
            title: (title?.isEmpty ?? true) ? nil : title,
            format: format,
            steps: steps,
            capTime: dto.capTime.flatMap { $0 > 0 ? $0 : nil },
            rounds: dto.rounds.map { Int($0.rounded()) }.flatMap { $0 > 0 ? $0 : nil },
            intervalSeconds: dto.intervalSeconds.flatMap { $0 > 0 ? $0 : nil }
        )
    }
}
