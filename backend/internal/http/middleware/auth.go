package middleware

import (
	"context"
	"errors"
	"net/http"

	"digrone/internal/store"
	"github.com/jackc/pgx/v4"
)

type sessionKey struct{}

func SessionFromContext(ctx context.Context) store.Session {
	return ctx.Value(sessionKey{}).(store.Session)
}

// RequireLogin protects the current-user endpoint and all write routes.
// Every account in the configured realm is an editor.
func RequireLogin(s *store.Store) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Cache-Control", "no-store")
			cookie, err := r.Cookie(store.SessionCookie)
			if err != nil {
				http.Error(w, "Login required", http.StatusUnauthorized)
				return
			}
			session, err := s.GetSession(r.Context(), cookie.Value)
			if errors.Is(err, pgx.ErrNoRows) {
				http.Error(w, "Login required", http.StatusUnauthorized)
				return
			}
			if err != nil {
				http.Error(w, "Could not load session", http.StatusInternalServerError)
				return
			}
			next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), sessionKey{}, session)))
		})
	}
}
