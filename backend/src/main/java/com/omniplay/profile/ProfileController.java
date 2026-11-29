package com.omniplay.profile;

import com.omniplay.dto.response.UserProfileResponse;
import com.omniplay.dto.response.UserRewardsResponse;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/me")
public class ProfileController {
    private final ProfileService service;

    public ProfileController(ProfileService service) {
        this.service = service;
    }

    @GetMapping("/profile")
    public UserProfileResponse getProfile(@AuthenticationPrincipal Jwt jwt) {
        return service.getProfile(UUID.fromString(jwt.getSubject()));
    }

    @GetMapping("/rewards")
    public UserRewardsResponse getRewards(@AuthenticationPrincipal Jwt jwt) {
        return service.getRewards(UUID.fromString(jwt.getSubject()));
    }
}
