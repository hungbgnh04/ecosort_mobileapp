package com.ecosort.server.api;

import com.ecosort.server.common.ApiException;
import com.ecosort.server.domain.*;
import com.ecosort.server.repository.*;
import com.ecosort.server.service.SessionUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api")
public class WasteGuideApiController {
    private final SessionUserService sessionUser;
    private final WasteCategoryRepo categories;
    private final WasteGuideRepo guides;
    private final WasteGuideStepRepo steps;
    private final PointTransactionRepo pointTransactions;
    private final UserRepository users;

    public WasteGuideApiController(
            SessionUserService sessionUser,
            WasteCategoryRepo categories,
            WasteGuideRepo guides,
            WasteGuideStepRepo steps,
            PointTransactionRepo pointTransactions,
            UserRepository users
    ) {
        this.sessionUser = sessionUser;
        this.categories = categories;
        this.guides = guides;
        this.steps = steps;
        this.pointTransactions = pointTransactions;
        this.users = users;
    }

    @GetMapping("/waste/categories")
    public List<CategoryDto> listCategories() {
        return categories.findAll().stream().map(CategoryDto::from).toList();
    }

    @GetMapping("/waste/guides/{categoryKey}")
    public GuideDto getGuide(@PathVariable String categoryKey) {
        WasteCategory category = categories.findByKey(categoryKey)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Waste category not found."));
        WasteGuide guide = guides.findByCategoryAndActiveTrue(category)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Waste guide not found."));
        return GuideDto.from(guide, steps.findByGuideOrderByOrderAsc(guide));
    }

    @PostMapping("/waste/guides/{guideId}/complete")
    @Transactional
    public CompleteGuideResult completeGuide(@PathVariable Long guideId, HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        WasteGuide guide = guides.findById(guideId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Waste guide not found."));

        if (pointTransactions.existsByUserAndSourceTypeAndSourceId(user, "GUIDE_COMPLETED", guide.getId())) {
            return new CompleteGuideResult(guide.getId(), 0, user.getTotalPoints(), true);
        }

        int earned = steps.findByGuideOrderByOrderAsc(guide).stream().mapToInt(WasteGuideStep::getPoints).sum();
        if (earned <= 0) earned = 1;

        user.setTotalPoints(user.getTotalPoints() + earned);
        user.touch();
        users.save(user);

        PointTransaction tx = new PointTransaction();
        tx.setUser(user);
        tx.setSourceType("GUIDE_COMPLETED");
        tx.setSourceId(guide.getId());
        tx.setPoints(earned);
        tx.setDescription("Hoàn thành hướng dẫn: " + guide.getTitle());
        pointTransactions.save(tx);

        return new CompleteGuideResult(guide.getId(), earned, user.getTotalPoints(), false);
    }

    @GetMapping("/points/history")
    public List<PointTransactionDto> pointHistory(HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        return pointTransactions.findByUserOrderByCreatedAtDesc(user).stream().map(PointTransactionDto::from).toList();
    }

    @GetMapping("/points/me")
    public UserPointDto myPoints(HttpServletRequest request) {
        User user = sessionUser.requireUser(request);
        return new UserPointDto(user.getId(), user.getDisplayName(), user.getTotalPoints());
    }

    @GetMapping("/points/leaderboard")
    public List<UserPointDto> leaderboard() {
        return users.findTop20ByStatusOrderByTotalPointsDesc("ACTIVE")
                .stream()
                .map(u -> new UserPointDto(u.getId(), u.getDisplayName(), u.getTotalPoints()))
                .toList();
    }

    public record CategoryDto(Long id, String key, String label, String description, String binLabel, Boolean recyclable) {
        static CategoryDto from(WasteCategory c) {
            return new CategoryDto(c.getId(), c.getKey(), c.getLabel(), c.getDescription(), c.getBinLabel(), c.getRecyclable());
        }
    }

    public record GuideDto(Long id, String categoryKey, String title, String summary, String recommendedBin, Boolean recyclable, List<StepDto> steps) {
        static GuideDto from(WasteGuide g, List<WasteGuideStep> steps) {
            return new GuideDto(
                    g.getId(),
                    g.getCategory().getKey(),
                    g.getTitle(),
                    g.getSummary(),
                    g.getRecommendedBin(),
                    g.getCategory().getRecyclable(),
                    steps.stream().map(StepDto::from).toList()
            );
        }
    }

    public record StepDto(Long id, Integer order, String title, String body, Integer points, String iconName, String imageAsset) {
        static StepDto from(WasteGuideStep s) {
            return new StepDto(s.getId(), s.getOrder(), s.getTitle(), s.getBody(), s.getPoints(), s.getIconName(), s.getImageAsset());
        }
    }

    public record CompleteGuideResult(Long guideId, Integer earnedPoints, Integer totalPoints, Boolean alreadyCompleted) {}

    public record PointTransactionDto(Long id, String sourceType, Long sourceId, Integer points, String description, String createdAt) {
        static PointTransactionDto from(PointTransaction tx) {
            return new PointTransactionDto(tx.getId(), tx.getSourceType(), tx.getSourceId(), tx.getPoints(), tx.getDescription(), tx.getCreatedAt().toString());
        }
    }

    public record UserPointDto(Long userId, String displayName, Integer totalPoints) {}
}
