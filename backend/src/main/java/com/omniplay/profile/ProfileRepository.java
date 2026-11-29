package com.omniplay.profile;

import com.omniplay.dto.response.ProfileBadgeResponse;
import java.sql.Timestamp;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class ProfileRepository {
    private final NamedParameterJdbcTemplate jdbc;

    public ProfileRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<UserProfileRow> findUserById(UUID userId) {
        String sql = """
                SELECT user_id, email, display_name, total_xp, level
                FROM users
                WHERE user_id = :userId
                """;
        return jdbc.query(sql, Map.of("userId", userId), (rs, rowNum) -> new UserProfileRow(
                rs.getObject("user_id", UUID.class),
                rs.getString("email"),
                rs.getString("display_name"),
                rs.getInt("total_xp"),
                rs.getInt("level"))).stream().findFirst();
    }

    public List<ProfileBadgeResponse> findBadgesForUser(UUID userId) {
        String sql = """
                SELECT b.badge_id, b.name, b.description, b.xp_threshold, ub.awarded_at
                FROM badges b
                LEFT JOIN user_badges ub
                  ON ub.badge_id = b.badge_id
                 AND ub.user_id = :userId
                ORDER BY b.xp_threshold ASC
                """;
        return jdbc.query(sql, Map.of("userId", userId), (rs, rowNum) -> {
            Timestamp awardedAt = rs.getTimestamp("awarded_at");
            return new ProfileBadgeResponse(
                    rs.getObject("badge_id", UUID.class),
                    rs.getString("name"),
                    rs.getString("description"),
                    rs.getInt("xp_threshold"),
                    awardedAt == null ? null : awardedAt.toInstant().truncatedTo(ChronoUnit.MICROS));
        });
    }

    public record UserProfileRow(
            UUID userId,
            String email,
            String displayName,
            int totalXp,
            int level) {}
}
