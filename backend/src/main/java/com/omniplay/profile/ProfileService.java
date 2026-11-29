package com.omniplay.profile;

import com.omniplay.common.error.ApiException;
import com.omniplay.common.error.ErrorCode;
import com.omniplay.dto.response.UserProfileResponse;
import com.omniplay.dto.response.UserRewardsResponse;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProfileService {
    private static final int XP_PER_LEVEL = 100;

    private final ProfileRepository repository;

    public ProfileService(ProfileRepository repository) {
        this.repository = repository;
    }

    @Transactional(readOnly = true)
    public UserProfileResponse getProfile(UUID userId) {
        var user = repository.findUserById(userId)
                .orElseThrow(() -> new ApiException(ErrorCode.NOT_FOUND));
        var badges = repository.findBadgesForUser(userId);
        return new UserProfileResponse(
                user.userId(),
                user.email(),
                user.displayName(),
                user.totalXp(),
                user.level(),
                badges);
    }

    @Transactional(readOnly = true)
    public UserRewardsResponse getRewards(UUID userId) {
        var user = repository.findUserById(userId)
                .orElseThrow(() -> new ApiException(ErrorCode.NOT_FOUND));
        var badges = repository.findBadgesForUser(userId);
        int totalXp = Math.max(0, user.totalXp());
        int level = 1 + (totalXp / XP_PER_LEVEL);
        int xpInCurrentLevel = totalXp % XP_PER_LEVEL;
        int xpToNextLevel = XP_PER_LEVEL - xpInCurrentLevel;
        return new UserRewardsResponse(
                totalXp,
                level,
                xpInCurrentLevel,
                xpToNextLevel,
                badges);
    }
}
